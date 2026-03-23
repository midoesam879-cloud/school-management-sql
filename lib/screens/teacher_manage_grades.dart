// screens/teacher_screens/teacher_manage_grades.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_provider.dart';
import '../../services/sql_server_service.dart';

class TeacherManageGrades extends StatefulWidget {
  const TeacherManageGrades({Key? key}) : super(key: key);

  @override
  State<TeacherManageGrades> createState() => _TeacherManageGradesState();
}

class _TeacherManageGradesState extends State<TeacherManageGrades> {
  final SqlServerService _dbService = SqlServerService();

  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _students = [];

  int? _selectedClassId;
  int? _selectedStudentId;

  final _gradeController = TextEditingController();
  bool _isLoading = false;
  bool _isConnecting = false;

  int? _teacherId;
  int? _teacherSubjectId;
  String? _teacherSubjectName;

  @override
  void initState() {
    super.initState();
    _initTeacher();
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

  Future<void> _initTeacher() async {
    await _ensureConnection();

    final authProvider = context.read<AuthProvider>();
    final user = authProvider.currentUser;

    if (user == null || user['id'] == null) return;

    setState(() {
      _teacherId = user['id'] as int;
      _teacherSubjectName = user['subject'] as String;
    });

    // ✅ نحول اسم المادة لـ subjectId
    if (_teacherSubjectName != null) {
      _teacherSubjectId = await _dbService.getSubjectIdByName(_teacherSubjectName!);
    }

    _loadData();
  }

  Future<void> _loadData() async {
    if (_teacherId == null) return;

    try {
      final classes = await _dbService.getTeacherClasses(_teacherId!);
      setState(() {
        _classes = classes;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في تحميل الفصول: $e')),
        );
      }
    }
  }

  Future<void> _loadClassStudents(int classId) async {
    try {
      final students = await _dbService.getClassStudents(classId);
      setState(() {
        _students = students;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في تحميل الطلاب: $e')),
        );
      }
    }
  }

  Future<void> _addGrade() async {
    if (_selectedClassId == null ||
        _selectedStudentId == null ||
        _teacherSubjectId == null ||
        _gradeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى ملء جميع الحقول')),
      );
      return;
    }

    // Validate grade
    final grade = double.tryParse(_gradeController.text);
    if (grade == null || grade < 0 || grade > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال درجة صحيحة بين 0 و 100')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _ensureConnection();

      await _dbService.addGrade(
        _selectedStudentId!,
        _teacherId!,
        _teacherSubjectId!, // ✅ مادة المدرس فقط
        grade,
      );

      _gradeController.clear();
      setState(() {
        _selectedStudentId = null;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم إضافة درجة $_teacherSubjectName بنجاح',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في إضافة الدرجة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _gradeController.dispose();
    super.dispose();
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

    if (_classes.isEmpty) {
      return const Center(
        child: Text(
          'لا يوجد فصول مسندة لهذا المدرس',
          style: TextStyle(fontSize: 18),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إدارة درجات مادة: $_teacherSubjectName',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 8),
                Text(
                  'يمكنك إضافة درجات للطلاب في مادتك فقط',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                  textDirection: TextDirection.rtl,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Card(
            elevation: 5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  /// CLASS
                  DropdownButtonFormField<int>(
                    value: _selectedClassId,
                    items: _classes
                        .map(
                          (c) => DropdownMenuItem<int>(
                        value: c['id'] as int,
                        child: Text(c['name'] ?? ''),
                      ),
                    )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedClassId = value;
                        _students = [];
                        _selectedStudentId = null;
                      });
                      if (value != null) {
                        _loadClassStudents(value);
                      }
                    },
                    decoration: _inputDecoration('اختر الفصل', Icons.class_),
                  ),
                  const SizedBox(height: 15),

                  /// STUDENT
                  DropdownButtonFormField<int>(
                    value: _selectedStudentId,
                    items: _students
                        .map(
                          (s) => DropdownMenuItem<int>(
                        value: s['id'] as int,
                        child: Text(s['name'] ?? ''),
                      ),
                    )
                        .toList(),
                    onChanged: _students.isEmpty
                        ? null
                        : (value) => setState(() => _selectedStudentId = value),
                    decoration: _inputDecoration('اختر الطالب', Icons.person),
                  ),
                  const SizedBox(height: 15),

                  /// GRADE
                  TextField(
                    controller: _gradeController,
                    keyboardType: TextInputType.number,
                    decoration: _inputDecoration('الدرجة (0-100)', Icons.grade),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: (_isLoading || _isConnecting) ? null : _addGrade,
                      style: ElevatedButton.styleFrom(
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
                        'إضافة درجة',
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

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      filled: true,
      fillColor: Colors.grey.shade50,
    );
  }
}