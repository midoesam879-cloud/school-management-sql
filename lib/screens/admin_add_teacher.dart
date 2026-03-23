// lib/screens/admin_screens/admin_add_teacher.dart
import 'package:flutter/material.dart';
import '../../services/sql_server_service.dart';

class AdminAddTeacher extends StatefulWidget {
  const AdminAddTeacher({Key? key}) : super(key: key);

  @override
  State<AdminAddTeacher> createState() => _AdminAddTeacherState();
}

class _AdminAddTeacherState extends State<AdminAddTeacher> with SingleTickerProviderStateMixin {
  // Controllers
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _searchController = TextEditingController();

  // Selected values
  String? _selectedSubject;
  bool _isHeadTeacher = false;
  String? _selectedRole = 'teacher'; // teacher, social_worker

  // Data lists
  final SqlServerService _dbService = SqlServerService();
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _teachers = [];
  List<Map<String, dynamic>> _filteredTeachers = [];

  // UI State
  bool _isLoading = false;
  bool _isConnecting = false;
  String? _errorMessage;
  String? _successMessage;

  // Tab controller
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadSubjects();
    _loadTeachers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _qualificationController.dispose();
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

  Future<void> _loadSubjects() async {
    try {
      await _ensureConnection();
      final subjects = await _dbService.getAllSubjects();
      setState(() => _subjects = subjects);
    } catch (e) {
      _showMessage('خطأ في تحميل المواد: $e');
    }
  }

  Future<void> _loadTeachers() async {
    try {
      await _ensureConnection();
      final teachers = await _dbService.getAllTeachers();
      setState(() {
        _teachers = teachers;
        _filteredTeachers = teachers;
      });
    } catch (e) {
      _showMessage('خطأ في تحميل المعلمين: $e');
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
    return _teachers.any((t) => t['username'] == username);
  }

  // ================= ADD TEACHER =================

  Future<void> _addTeacher() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    // Validation
    if (name.isEmpty || username.isEmpty || password.isEmpty || _selectedSubject == null) {
      _showMessage('يرجى ملء جميع الحقول المطلوبة', isError: true);
      return;
    }

    if (!_isValidName(name)) {
      _showMessage('الاسم يجب أن يحتوي على حروف فقط', isError: true);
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
      _showMessage('رقم الهاتف غير صالح (يجب أن يبدأ بـ 01 ويتكون من 11 رقم)', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _ensureConnection();

      // Get subject ID
      final subjectId = await _dbService.getSubjectIdByName(_selectedSubject!);

      // Insert teacher
      final teacherId = await _dbService.addTeacher(
        name,
        _selectedSubject!,
        username,
        password,
      );

      // Insert additional info
      await _dbService.executeNonQuery('''
        UPDATE teachers SET 
          email = '${_emailController.text}',
          phone = '${_phoneController.text}',
          qualification = '${_qualificationController.text}',
          role = '${_selectedRole}',
          isHead = ${_isHeadTeacher ? 1 : 0},
          created_at = GETDATE()
        WHERE id = $teacherId
      ''');

      // If head teacher, add to head_teachers table
      if (_isHeadTeacher) {
        await _dbService.executeNonQuery('''
          INSERT INTO head_teachers (teacher_id, subject_id, assigned_date)
          VALUES ($teacherId, $subjectId, GETDATE())
        ''');
      }

      // Clear form
      _nameController.clear();
      _usernameController.clear();
      _passwordController.clear();
      _emailController.clear();
      _phoneController.clear();
      _qualificationController.clear();
      setState(() {
        _selectedSubject = null;
        _isHeadTeacher = false;
        _selectedRole = 'teacher';
      });

      await _loadTeachers();

      setState(() {
        _successMessage = 'تم إضافة المعلم بنجاح';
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

  Future<void> _deleteTeacher(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل أنت متأكد من حذف هذا المعلم؟'),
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

      // Delete from head_teachers first if exists
      await _dbService.executeNonQuery('DELETE FROM head_teachers WHERE teacher_id = $id');

      // Delete teacher
      await _dbService.executeNonQuery('DELETE FROM teachers WHERE id = $id');

      await _loadTeachers();

      _showMessage('تم حذف المعلم بنجاح', isError: false);

    } catch (e) {
      _showMessage('خطأ في حذف المعلم: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _filterTeachers(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredTeachers = _teachers;
      } else {
        _filteredTeachers = _teachers.where((teacher) {
          return teacher['name'].toString().toLowerCase().contains(query.toLowerCase()) ||
              teacher['username'].toString().toLowerCase().contains(query.toLowerCase()) ||
              teacher['subject'].toString().toLowerCase().contains(query.toLowerCase());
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
          title: const Text('إدارة المعلمين'),
          backgroundColor: Colors.blue.shade700,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(icon: Icon(Icons.person_add), text: 'إضافة معلم'),
              Tab(icon: Icon(Icons.list), text: 'قائمة المعلمين'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildAddTeacherTab(),
            _buildTeachersListTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAddTeacherTab() {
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
                      Icon(Icons.person_add, color: Colors.blue),
                      SizedBox(width: 8),
                      Text(
                        'بيانات المعلم',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Role Selection
                  Row(
                    children: [
                      Expanded(
                        child: _buildRoleChip('teacher', 'معلم', Icons.person),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildRoleChip('social_worker', 'أخصائي', Icons.people),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),

                  // Name Field
                  TextField(
                    controller: _nameController,
                    decoration: _inputDecoration('الاسم الكامل *', Icons.person),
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

                  // Subject Dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedSubject,
                    items: _subjects.map((s) {
                      return DropdownMenuItem<String>(
                        value: s['name'],
                        child: Text(s['name']),
                      );
                    }).toList(),
                    onChanged: (value) => setState(() => _selectedSubject = value),
                    decoration: _inputDecoration('المادة *', Icons.book),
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

                  // Qualification Field
                  TextField(
                    controller: _qualificationController,
                    decoration: _inputDecoration('المؤهل العلمي', Icons.school),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 15),

                  // Head Teacher Checkbox
                  if (_selectedRole == 'teacher')
                    CheckboxListTile(
                      title: const Text('رئيس مادة'),
                      value: _isHeadTeacher,
                      onChanged: (value) => setState(() => _isHeadTeacher = value ?? false),
                      secondary: const Icon(Icons.star, color: Colors.amber),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),

                  const SizedBox(height: 20),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _addTeacher,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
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
                        'إضافة معلم',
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

  Widget _buildRoleChip(String role, String label, IconData icon) {
    final isSelected = _selectedRole == role;
    return FilterChip(
      label: Text(label),
      avatar: Icon(icon, size: 18),
      selected: isSelected,
      onSelected: (selected) {
        setState(() => _selectedRole = role);
      },
      backgroundColor: Colors.grey.shade100,
      selectedColor: Colors.blue.shade100,
      checkmarkColor: Colors.blue,
    );
  }

  Widget _buildTeachersListTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            onChanged: _filterTeachers,
            decoration: InputDecoration(
              labelText: 'بحث عن معلم...',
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
          child: _filteredTeachers.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people_outline, size: 80, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'لا يوجد معلمين',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                ),
              ],
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _filteredTeachers.length,
            itemBuilder: (context, index) {
              final teacher = _filteredTeachers[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: (teacher['isHead'] == 1)
                        ? Colors.amber.shade100
                        : Colors.blue.shade100,
                    child: Icon(
                      (teacher['isHead'] == 1) ? Icons.star : Icons.person,
                      color: (teacher['isHead'] == 1)
                          ? Colors.amber.shade700
                          : Colors.blue.shade700,
                    ),
                  ),
                  title: Text(
                    teacher['name'] ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('المادة: ${teacher['subject'] ?? ''}'),
                      if (teacher['email'] != null && teacher['email'].isNotEmpty)
                        Text(teacher['email']),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteTeacher(teacher['id']),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Colors.blue.shade700),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.blue.shade700, width: 2),
      ),
    );
  }
}