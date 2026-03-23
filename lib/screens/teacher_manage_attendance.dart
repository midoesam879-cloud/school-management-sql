// screens/teacher_screens/teacher_manage_attendance.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_provider.dart';
import '../../services/sql_server_service.dart';

class TeacherManageAttendance extends StatefulWidget {
  const TeacherManageAttendance({Key? key}) : super(key: key);

  @override
  State<TeacherManageAttendance> createState() =>
      _TeacherManageAttendanceState();
}

class _TeacherManageAttendanceState extends State<TeacherManageAttendance> {
  final SqlServerService _dbService = SqlServerService();

  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _students = [];

  int? _selectedClassId;
  DateTime _selectedDate = DateTime.now();

  Map<int, String> _attendance = {};
  bool _isLoading = false;
  bool _isConnecting = false;

  int? _teacherId;
  int? _subjectId;
  String? _subjectName;

  // قائمة حالات الحضور المتاحة
  final List<String> _attendanceStatuses = ['حاضر', 'غائب', 'متأخر', 'معذر'];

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

    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;

    if (user == null) return;

    setState(() {
      _teacherId = user['id'];
      _subjectName = user['subject'];
    });

    if (_subjectName != null) {
      _subjectId = await _dbService.getSubjectIdByName(_subjectName!);
    }

    try {
      final classes = await _dbService.getTeacherClasses(_teacherId!);
      setState(() => _classes = classes);
    } catch (e) {
      _showMsg('خطأ في تحميل الفصول: $e');
    }
  }

  Future<void> _loadStudents(int classId) async {
    try {
      final students = await _dbService.getClassStudents(classId);

      // التحقق من حالات الحضور المسجلة مسبقاً لهذا اليوم
      final date = _selectedDate.toIso8601String().split('T')[0];

      Map<int, String> initialAttendance = {};

      for (var student in students) {
        final studentId = student['id'] as int;

        // التحقق مما إذا كان قد تم تسجيل حضور لهذا الطالب مسبقاً
        final hasAttendance = await _dbService.hasAttendanceForDay(
          studentId,
          _subjectId!,
          date,
        );

        if (hasAttendance) {
          // هنا يمكن إضافة منطق لجلب حالة الحضور الحالية
          // هذا يتطلب دالة جديدة في SqlServerService
          initialAttendance[studentId] = 'حاضر'; // قيمة افتراضية مؤقتة
        } else {
          initialAttendance[studentId] = 'حاضر'; // القيمة الافتراضية
        }
      }

      setState(() {
        _students = students;
        _attendance = initialAttendance;
      });
    } catch (e) {
      _showMsg('خطأ في تحميل الطلاب: $e');
    }
  }

  Future<void> _saveAttendance() async {
    if (_teacherId == null ||
        _subjectId == null ||
        _selectedClassId == null) {
      _showMsg('يرجى اختيار الفصل');
      return;
    }

    if (_students.isEmpty) {
      _showMsg('لا يوجد طلاب في هذا الفصل');
      return;
    }

    final date = _selectedDate.toIso8601String().split('T')[0]; // ✅ String

    setState(() => _isLoading = true);

    try {
      await _ensureConnection();

      int savedCount = 0;
      int skippedCount = 0;

      for (final entry in _attendance.entries) {
        final exists = await _dbService.hasAttendanceForDay(
          entry.key,
          _subjectId!,
          date,
        );

        if (exists) {
          // إذا كان موجوداً، نقوم بتحديثه
          // هذا يتطلب دالة updateAttendance في SqlServerService
          skippedCount++;
          continue;
        }

        await _dbService.addAttendance(
          entry.key,
          _teacherId!,
          _subjectId!,
          date,
          entry.value,
        );
        savedCount++;
      }

      if (mounted) {
        String message;
        if (savedCount > 0 && skippedCount > 0) {
          message = 'تم حفظ $savedCount طلاب، تخطي $skippedCount طلاب (مسجل مسبقاً)';
        } else if (savedCount > 0) {
          message = 'تم حفظ حضور $_subjectName بنجاح لـ $savedCount طلاب';
        } else {
          message = 'جميع الطلاب مسجل حضورهم مسبقاً';
        }

        _showMsg(message, isError: false);
      }
    } catch (e) {
      _showMsg('حدث خطأ أثناء الحفظ: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMsg(String msg, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _selectDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      locale: const Locale('ar', 'AE'),
    );

    if (d != null) {
      setState(() => _selectedDate = d);
      // إعادة تحميل الطلاب إذا كان هناك فصل محدد
      if (_selectedClassId != null) {
        _loadStudents(_selectedClassId!);
      }
    }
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
      child: SingleChildScrollView(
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
                    'حضور وغياب مادة $_subjectName',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يمكنك تسجيل حضور الطلاب في مادتك',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    DropdownButtonFormField<int>(
                      value: _selectedClassId,
                      items: _classes
                          .map(
                            (c) => DropdownMenuItem<int>(
                          value: c['id'],
                          child: Text(c['name'] ?? ''),
                        ),
                      )
                          .toList(),
                      onChanged: (v) {
                        setState(() {
                          _selectedClassId = v;
                          _students.clear();
                        });
                        if (v != null) _loadStudents(v);
                      },
                      decoration: _input('اختر الفصل', Icons.class_),
                    ),
                    const SizedBox(height: 15),

                    InkWell(
                      onTap: _selectDate,
                      child: InputDecorator(
                        decoration: _input('التاريخ', Icons.calendar_today),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${_selectedDate.year}/${_selectedDate.month}/${_selectedDate.day}',
                              style: const TextStyle(fontSize: 16),
                            ),
                            const Icon(Icons.arrow_drop_down),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            if (_students.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'عدد الطلاب: ${_students.length}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          for (var student in _students) {
                            _attendance[student['id']] = 'حاضر';
                          }
                        });
                      },
                      child: const Text('تحديد الكل حاضر'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _students.length,
                itemBuilder: (_, i) {
                  final s = _students[i];
                  final id = s['id'] as int;

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      title: Text(
                        s['name'] ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text('رقم الطالب: $id'),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: DropdownButton<String>(
                          value: _attendance[id],
                          items: _attendanceStatuses
                              .map(
                                (status) => DropdownMenuItem(
                              value: status,
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: status == 'حاضر'
                                      ? Colors.green
                                      : status == 'غائب'
                                      ? Colors.red
                                      : status == 'متأخر'
                                      ? Colors.orange
                                      : Colors.blue,
                                ),
                              ),
                            ),
                          )
                              .toList(),
                          onChanged: (v) => setState(() => _attendance[id] = v!),
                          underline: const SizedBox(),
                          icon: const Icon(Icons.arrow_drop_down),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ] else if (_selectedClassId != null) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('لا يوجد طلاب في هذا الفصل'),
                ),
              ),
            ],

            const SizedBox(height: 20),

            if (_students.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: (_isLoading || _isConnecting) ? null : _saveAttendance,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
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
                    'حفظ الحضور',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  InputDecoration _input(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      filled: true,
      fillColor: Colors.grey.shade50,
    );
  }
}