// screens/admin_screens/admin_add_student.dart
import 'package:flutter/material.dart';
import '../../services/sql_server_service.dart';

class AdminAddStudent extends StatefulWidget {
  const AdminAddStudent({Key? key}) : super(key: key);

  @override
  State<AdminAddStudent> createState() => _AdminAddStudentState();
}

class _AdminAddStudentState extends State<AdminAddStudent> with SingleTickerProviderStateMixin {
  // Controllers
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _parentNameController = TextEditingController();
  final _parentPhoneController = TextEditingController();
  final _searchController = TextEditingController();

  // Selected values
  String? _selectedGrade;
  int? _selectedClassId;
  String? _selectedGender;
  DateTime? _selectedBirthDate;

  // Data lists
  final SqlServerService _dbService = SqlServerService();
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _students = [];
  List<Map<String, dynamic>> _filteredStudents = [];

  // UI State
  bool _isLoading = false;
  bool _isConnecting = false;
  String? _errorMessage;
  String? _successMessage;

  // Tab controller
  late TabController _tabController;

  // Lists
  final List<String> _grades = [
    'الصف الأول الابتدائي',
    'الصف الثاني الابتدائي',
    'الصف الثالث الابتدائي',
    'الصف الرابع الابتدائي',
    'الصف الخامس الابتدائي',
    'الصف السادس الابتدائي',
    'الصف الأول الإعدادي',
    'الصف الثاني الإعدادي',
    'الصف الثالث الإعدادي',
    'الصف الأول الثانوي',
    'الصف الثاني الثانوي',
    'الصف الثالث الثانوي',
  ];

  final List<String> _genders = ['ذكر', 'أنثى'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadClasses();
    _loadStudents();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _parentNameController.dispose();
    _parentPhoneController.dispose();
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _ensureConnection() async {
    if (!_dbService.isConnected) {
      setState(() => _isConnecting = true);
      try {
        await _dbService.connect();
      } finally {
        setState(() => _isConnecting = false);
      }
    }
  }

  Future<void> _loadClasses() async {
    try {
      await _ensureConnection();
      final classes = await _dbService.getAllClasses();
      setState(() => _classes = classes);
    } catch (e) {
      _showMessage('خطأ في تحميل الفصول: $e');
    }
  }

  Future<void> _loadStudents() async {
    try {
      await _ensureConnection();
      final students = await _dbService.getAllStudents();
      setState(() {
        _students = students;
        _filteredStudents = students;
      });
    } catch (e) {
      _showMessage('خطأ في تحميل الطلاب: $e');
    }
  }

  // ================= VALIDATORS =================

  bool _isValidName(String value) {
    return RegExp(r'^[a-zA-Z\u0600-\u06FF\s]+$').hasMatch(value);
  }

  bool _isValidUsername(String value) {
    return RegExp(r'^[a-zA-Z0-9_\u0600-\u06FF]+$').hasMatch(value);
  }

  bool _isValidEmail(String value) {
    if (value.isEmpty) return true;
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value);
  }

  bool _isValidPhone(String value) {
    if (value.isEmpty) return true;
    return RegExp(r'^01[0-2,5]{1}[0-9]{8}$').hasMatch(value);
  }

  bool _usernameExists(String username) {
    return _students.any((s) => s['username'] == username);
  }

  // ================= ADD STUDENT =================

  Future<void> _addStudent() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    // Validation
    if (name.isEmpty || username.isEmpty || password.isEmpty ||
        _selectedGrade == null || _selectedClassId == null) {
      _showMessage('يرجى ملء جميع الحقول المطلوبة', isError: true);
      return;
    }

    if (!_isValidName(name)) {
      _showMessage('اسم الطالب يجب أن يحتوي على حروف فقط', isError: true);
      return;
    }

    if (!_isValidUsername(username)) {
      _showMessage('اسم المستخدم يجب أن يحتوي على حروف وأرقام فقط', isError: true);
      return;
    }

    if (_usernameExists(username)) {
      _showMessage('اسم المستخدم مستخدم من قبل', isError: true);
      return;
    }

    if (_emailController.text.isNotEmpty && !_isValidEmail(_emailController.text)) {
      _showMessage('البريد الإلكتروني غير صالح', isError: true);
      return;
    }

    if (_phoneController.text.isNotEmpty && !_isValidPhone(_phoneController.text)) {
      _showMessage('رقم الهاتف غير صالح', isError: true);
      return;
    }

    if (_parentPhoneController.text.isNotEmpty && !_isValidPhone(_parentPhoneController.text)) {
      _showMessage('رقم هاتف ولي الأمر غير صالح', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _ensureConnection();

      // Insert student
      final studentId = await _dbService.addStudent(
        name,
        username,
        password,
        _selectedGrade!,
        _selectedClassId!,
      );

      // Insert additional info
      await _dbService.executeNonQuery('''
        UPDATE students SET 
          email = '${_emailController.text}',
          phone = '${_phoneController.text}',
          address = '${_addressController.text}',
          gender = '${_selectedGender ?? ''}',
          birth_date = ${_selectedBirthDate != null ? "'${_selectedBirthDate!.toIso8601String().split('T')[0]}'" : 'NULL'},
          parent_name = '${_parentNameController.text}',
          parent_phone = '${_parentPhoneController.text}',
          created_at = GETDATE()
        WHERE id = $studentId
      ''');

      // Clear form
      _nameController.clear();
      _usernameController.clear();
      _passwordController.clear();
      _emailController.clear();
      _phoneController.clear();
      _addressController.clear();
      _parentNameController.clear();
      _parentPhoneController.clear();

      setState(() {
        _selectedGrade = null;
        _selectedClassId = null;
        _selectedGender = null;
        _selectedBirthDate = null;
      });

      await _loadStudents();

      setState(() {
        _successMessage = 'تم إضافة الطالب بنجاح';
      });

      // Switch to view tab after 2 seconds
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _successMessage = null);
          _tabController.animateTo(1);
        }
      });

    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ أثناء الإضافة: $e';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteStudent(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل أنت متأكد من حذف هذا الطالب؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      await _ensureConnection();

      // Delete related records first
      await _dbService.executeNonQuery('DELETE FROM grades WHERE studentId = $id');
      await _dbService.executeNonQuery('DELETE FROM attendance WHERE studentId = $id');
      await _dbService.executeNonQuery('DELETE FROM students WHERE id = $id');

      await _loadStudents();

      _showMessage('تم حذف الطالب بنجاح', isError: false);

    } catch (e) {
      _showMessage('خطأ في حذف الطالب: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _selectBirthDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 3650)), // 10 years ago
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('ar', 'AE'),
    );

    if (date != null) {
      setState(() => _selectedBirthDate = date);
    }
  }

  void _filterStudents(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredStudents = _students;
      } else {
        _filteredStudents = _students.where((student) {
          return student['name'].toString().toLowerCase().contains(query.toLowerCase()) ||
              student['username'].toString().toLowerCase().contains(query.toLowerCase()) ||
              student['gradeLevel'].toString().toLowerCase().contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  void _showMessage(String msg, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isConnecting) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('جاري الاتصال بقاعدة البيانات...'),
          ],
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة الطلاب'),
          backgroundColor: Colors.green.shade700,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(icon: Icon(Icons.person_add), text: 'إضافة طالب'),
              Tab(icon: Icon(Icons.list), text: 'قائمة الطلاب'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildAddStudentTab(),
            _buildStudentsListTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAddStudentTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          if (_successMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green.shade700),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_successMessage!)),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _successMessage = null),
                  ),
                ],
              ),
            ),

          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.error, color: Colors.red.shade700),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_errorMessage!)),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _errorMessage = null),
                  ),
                ],
              ),
            ),

          Card(
            elevation: 5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.person_add, color: Colors.green),
                      SizedBox(width: 8),
                      Text(
                        'بيانات الطالب',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Name Field
                  TextField(
                    controller: _nameController,
                    decoration: _inputDecoration('اسم الطالب *', Icons.person),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 15),

                  // Username Field
                  TextField(
                    controller: _usernameController,
                    decoration: _inputDecoration('اسم المستخدم *', Icons.account_circle),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 15),

                  // Password Field
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: _inputDecoration('كلمة المرور *', Icons.lock),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 15),

                  // Grade Dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedGrade,
                    items: _grades.map((g) {
                      return DropdownMenuItem<String>(
                        value: g,
                        child: Text(g),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedGrade = v),
                    decoration: _inputDecoration('الصف الدراسي *', Icons.school),
                  ),
                  const SizedBox(height: 15),

                  // Class Dropdown
                  DropdownButtonFormField<int>(
                    value: _selectedClassId,
                    items: _classes.map((c) {
                      return DropdownMenuItem<int>(
                        value: c['id'] as int,
                        child: Text('${c['name']} - ${c['gradeLevel']}'),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedClassId = v),
                    decoration: _inputDecoration('الفصل *', Icons.class_),
                  ),
                  const SizedBox(height: 15),

                  // Gender Dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedGender,
                    items: _genders.map((g) {
                      return DropdownMenuItem<String>(
                        value: g,
                        child: Text(g),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedGender = v),
                    decoration: _inputDecoration('الجنس', Icons.people),
                  ),
                  const SizedBox(height: 15),

                  // Birth Date
                  InkWell(
                    onTap: _selectBirthDate,
                    child: InputDecorator(
                      decoration: _inputDecoration('تاريخ الميلاد', Icons.cake),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _selectedBirthDate != null
                                ? '${_selectedBirthDate!.year}/${_selectedBirthDate!.month}/${_selectedBirthDate!.day}'
                                : 'اختر التاريخ',
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),

                  // Email Field
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _inputDecoration('البريد الإلكتروني', Icons.email),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 15),

                  // Phone Field
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: _inputDecoration('رقم الهاتف', Icons.phone),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 15),

                  // Address Field
                  TextField(
                    controller: _addressController,
                    maxLines: 2,
                    decoration: _inputDecoration('العنوان', Icons.location_on),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 20),

                  // Parent Information
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.family_restroom, color: Colors.green),
                            SizedBox(width: 8),
                            Text(
                              'معلومات ولي الأمر',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),

                        TextField(
                          controller: _parentNameController,
                          decoration: _inputDecoration('اسم ولي الأمر', Icons.person),
                          textDirection: TextDirection.rtl,
                        ),
                        const SizedBox(height: 10),

                        TextField(
                          controller: _parentPhoneController,
                          keyboardType: TextInputType.phone,
                          decoration: _inputDecoration('رقم هاتف ولي الأمر', Icons.phone),
                          textDirection: TextDirection.rtl,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _addStudent,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : const Text(
                        'إضافة طالب',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentsListTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            onChanged: _filterStudents,
            decoration: InputDecoration(
              labelText: 'بحث عن طالب...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              filled: true,
              fillColor: Colors.grey.shade50,
            ),
          ),
        ),
        Expanded(
          child: _filteredStudents.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people_outline, size: 80, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'لا يوجد طلاب',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                ),
              ],
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _filteredStudents.length,
            itemBuilder: (context, index) {
              final student = _filteredStudents[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ExpansionTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.green.shade100,
                    child: Text(
                      (student['name']?[0] ?? '?').toUpperCase(),
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    student['name'] ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('الصف: ${student['gradeLevel'] ?? ''}'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _buildInfoRow('اسم المستخدم', student['username'] ?? ''),
                          if (student['email'] != null && student['email'].isNotEmpty)
                            _buildInfoRow('البريد', student['email']),
                          if (student['phone'] != null && student['phone'].isNotEmpty)
                            _buildInfoRow('الهاتف', student['phone']),
                          if (student['parent_name'] != null && student['parent_name'].isNotEmpty)
                            _buildInfoRow('ولي الأمر', student['parent_name']),
                          const Divider(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () => _deleteStudent(student['id']),
                                icon: const Icon(Icons.delete, color: Colors.red),
                                label: const Text('حذف', style: TextStyle(color: Colors.red)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Colors.green.shade700),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.green.shade700, width: 2),
      ),
    );
  }
}