// screens/admin_screens/admin_add_class.dart
import 'package:flutter/material.dart';
import '../../services/sql_server_service.dart';

class AdminAddClass extends StatefulWidget {
  const AdminAddClass({Key? key}) : super(key: key);

  @override
  State<AdminAddClass> createState() => _AdminAddClassState();
}

class _AdminAddClassState extends State<AdminAddClass> with SingleTickerProviderStateMixin {
  // Controllers
  final _nameController = TextEditingController();
  final _capacityController = TextEditingController();
  final _roomNumberController = TextEditingController();
  final _searchController = TextEditingController();

  String? _selectedGrade;
  String? _selectedSection;
  String? _selectedAcademicYear;

  final SqlServerService _dbService = SqlServerService();
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _filteredClasses = [];

  bool _isLoading = false;
  bool _isConnecting = false;
  String? _errorMessage;
  String? _successMessage;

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

  final List<String> _sections = ['أ', 'ب', 'ج', 'د', 'ه', 'و'];

  final List<String> _academicYears = [
    '2023-2024',
    '2024-2025',
    '2025-2026',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadClasses();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _capacityController.dispose();
    _roomNumberController.dispose();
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
    setState(() => _isLoading = true);

    try {
      await _ensureConnection();
      final classes = await _dbService.getAllClasses();

      // Get additional info for each class
      List<Map<String, dynamic>> enrichedClasses = [];
      for (var classItem in classes) {
        final classId = classItem['id'];

        // Get student count
        final studentCount = await _dbService.executeQuery('''
          SELECT COUNT(*) as count FROM students WHERE classId = $classId
        ''');

        // Get teachers count
        final teacherCount = await _dbService.executeQuery('''
          SELECT COUNT(DISTINCT teacherId) as count FROM class_teacher WHERE classId = $classId
        ''');

        enrichedClasses.add({
          ...classItem,
          'studentCount': studentCount.isNotEmpty ? studentCount.first['count'] : 0,
          'teacherCount': teacherCount.isNotEmpty ? teacherCount.first['count'] : 0,
        });
      }

      setState(() {
        _classes = enrichedClasses;
        _filteredClasses = enrichedClasses;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في تحميل الفصول: $e';
        _isLoading = false;
      });
    }
  }

  // ================= ADD CLASS =================

  Future<void> _addClass() async {
    final name = _nameController.text.trim();
    final capacityText = _capacityController.text.trim();
    final roomNumber = _roomNumberController.text.trim();

    // Validation
    if (name.isEmpty || _selectedGrade == null || capacityText.isEmpty) {
      _showMessage('يرجى ملء جميع الحقول المطلوبة', isError: true);
      return;
    }

    final capacity = int.tryParse(capacityText);
    if (capacity == null) {
      _showMessage('السعة يجب أن تكون رقمًا', isError: true);
      return;
    }

    if (capacity < 5) {
      _showMessage('لا يمكن إنشاء فصل بسعة أقل من 5 طلاب', isError: true);
      return;
    }

    if (capacity > 50) {
      _showMessage('لا يمكن إنشاء فصل بسعة أكبر من 50 طالب', isError: true);
      return;
    }

    // Check if class name already exists
    final exists = _classes.any((c) =>
    c['name'] == name && c['gradeLevel'] == _selectedGrade
    );

    if (exists) {
      _showMessage('يوجد فصل بنفس الاسم والصف', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _ensureConnection();

      // Insert class
      final classId = await _dbService.addClass(
        name,
        _selectedGrade!,
        capacity,
      );

      // Insert additional info
      await _dbService.executeNonQuery('''
        UPDATE classes SET 
          section = '${_selectedSection ?? ''}',
          room_number = '$roomNumber',
          academic_year = '${_selectedAcademicYear ?? ''}',
          created_at = GETDATE()
        WHERE id = $classId
      ''');

      // Clear form
      _nameController.clear();
      _capacityController.clear();
      _roomNumberController.clear();

      setState(() {
        _selectedGrade = null;
        _selectedSection = null;
        _selectedAcademicYear = null;
      });

      await _loadClasses();

      setState(() {
        _successMessage = 'تم إضافة الفصل بنجاح';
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

  Future<void> _deleteClass(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل أنت متأكد من حذف هذا الفصل؟\nسيتم حذف جميع الطلاب المرتبطين بهذا الفصل'),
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
      await _dbService.executeNonQuery('DELETE FROM schedule WHERE classId = $id');
      await _dbService.executeNonQuery('DELETE FROM class_teacher WHERE classId = $id');
      await _dbService.executeNonQuery('UPDATE students SET classId = NULL WHERE classId = $id');
      await _dbService.executeNonQuery('DELETE FROM classes WHERE id = $id');

      await _loadClasses();

      _showMessage('تم حذف الفصل بنجاح', isError: false);

    } catch (e) {
      _showMessage('خطأ في حذف الفصل: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _filterClasses(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredClasses = _classes;
      } else {
        _filteredClasses = _classes.where((classItem) {
          return classItem['name'].toString().toLowerCase().contains(query.toLowerCase()) ||
              classItem['gradeLevel'].toString().toLowerCase().contains(query.toLowerCase()) ||
              (classItem['room_number']?.toString().toLowerCase().contains(query.toLowerCase()) ?? false);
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
          title: const Text('إدارة الفصول'),
          backgroundColor: Colors.orange.shade700,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(icon: Icon(Icons.add), text: 'إضافة فصل'),
              Tab(icon: Icon(Icons.list), text: 'قائمة الفصول'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildAddClassTab(),
            _buildClassesListTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAddClassTab() {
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
                      Icon(Icons.add, color: Colors.orange),
                      SizedBox(width: 8),
                      Text(
                        'إضافة فصل جديد',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Class Name Field
                  TextField(
                    controller: _nameController,
                    decoration: _inputDecoration('اسم الفصل *', Icons.class_),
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

                  // Section Dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedSection,
                    items: _sections.map((s) {
                      return DropdownMenuItem<String>(
                        value: s,
                        child: Text('شعبة $s'),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedSection = v),
                    decoration: _inputDecoration('الشعبة', Icons.view_module),
                  ),
                  const SizedBox(height: 15),

                  // Academic Year Dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedAcademicYear,
                    items: _academicYears.map((y) {
                      return DropdownMenuItem<String>(
                        value: y,
                        child: Text(y),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedAcademicYear = v),
                    decoration: _inputDecoration('العام الدراسي', Icons.calendar_today),
                  ),
                  const SizedBox(height: 15),

                  // Room Number Field
                  TextField(
                    controller: _roomNumberController,
                    decoration: _inputDecoration('رقم الفصل', Icons.room),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 15),

                  // Capacity Field
                  TextField(
                    controller: _capacityController,
                    keyboardType: TextInputType.number,
                    decoration: _inputDecoration('السعة (عدد الطلاب) *', Icons.people),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 20),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _addClass,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange.shade700,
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
                        'إضافة الفصل',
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

  Widget _buildClassesListTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            onChanged: _filterClasses,
            decoration: InputDecoration(
              labelText: 'بحث عن فصل...',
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
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredClasses.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.class_outlined, size: 80, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'لا يوجد فصول',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                ),
              ],
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _filteredClasses.length,
            itemBuilder: (context, index) {
              final classItem = _filteredClasses[index];
              final occupancyRate = (classItem['studentCount'] ?? 0) / (classItem['capacity'] ?? 1) * 100;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.orange.shade50,
                        Colors.white,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.orange.shade100,
                      child: Text(
                        classItem['name']?[0] ?? '?',
                        style: TextStyle(
                          color: Colors.orange.shade700,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      classItem['name'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الصف: ${classItem['gradeLevel'] ?? ''}'),
                        if (classItem['section'] != null && classItem['section'].isNotEmpty)
                          Text('الشعبة: ${classItem['section']}'),
                      ],
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildInfoRow('رقم الفصل', classItem['room_number'] ?? 'غير محدد'),
                            _buildInfoRow('السعة', '${classItem['capacity']} طالب'),
                            _buildInfoRow('عدد الطلاب', '${classItem['studentCount'] ?? 0} طالب'),
                            _buildInfoRow('عدد المعلمين', '${classItem['teacherCount'] ?? 0} معلم'),

                            // Occupancy Progress Bar
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: occupancyRate / 100,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                occupancyRate > 90 ? Colors.red : Colors.green,
                              ),
                            ),
                            Text(
                              'نسبة الإشغال: ${occupancyRate.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 12,
                                color: occupancyRate > 90 ? Colors.red : Colors.green,
                              ),
                            ),

                            const Divider(height: 20),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _deleteClass(classItem['id']),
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(value),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Colors.orange.shade700),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.orange.shade700, width: 2),
      ),
    );
  }
}