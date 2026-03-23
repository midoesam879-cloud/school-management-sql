// screens/admin_screens/admin_manage_schedule.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/sql_server_service.dart';
import '../../services/auth_provider.dart';

class AdminManageSchedule extends StatefulWidget {
  const AdminManageSchedule({Key? key}) : super(key: key);

  @override
  State<AdminManageSchedule> createState() => _AdminManageScheduleState();
}

class _AdminManageScheduleState extends State<AdminManageSchedule> with SingleTickerProviderStateMixin {
  final SqlServerService _dbService = SqlServerService();

  // Form fields
  int? _selectedClassId;
  int? _selectedTeacherId;
  int? _selectedPeriod;
  String? _selectedDay;
  int? _selectedSubjectId;

  // Lists
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _teachers = [];
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _schedules = [];
  List<Map<String, dynamic>> _teacherClasses = [];

  // UI State
  bool _isLoading = false;
  bool _isConnecting = false;
  String? _errorMessage;
  String? _successMessage;

  // Tab controller
  late TabController _tabController;

  // Days of week
  final List<Map<String, String>> _days = const [
    {'en': 'Sunday', 'ar': 'الأحد'},
    {'en': 'Monday', 'ar': 'الاثنين'},
    {'en': 'Tuesday', 'ar': 'الثلاثاء'},
    {'en': 'Wednesday', 'ar': 'الأربعاء'},
    {'en': 'Thursday', 'ar': 'الخميس'},
    {'en': 'Friday', 'ar': 'الجمعة'},
    {'en': 'Saturday', 'ar': 'السبت'},
  ];

  final List<int> _periods = [1, 2, 3, 4, 5, 6, 7];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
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

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      await _ensureConnection();

      final classes = await _dbService.getAllClasses();
      final teachers = await _dbService.getAllTeachers();
      final subjects = await _dbService.getAllSubjects();

      setState(() {
        _classes = classes;
        _teachers = teachers;
        _subjects = subjects;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في تحميل البيانات: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadSchedule() async {
    if (_selectedClassId == null) return;

    try {
      final schedules = await _dbService.getClassSchedule(_selectedClassId!);

      // ترتيب الجدول حسب اليوم ورقم الحصة
      schedules.sort((a, b) {
        final dayCompare = _getDayOrder(a['dayOfWeek']).compareTo(_getDayOrder(b['dayOfWeek']));
        if (dayCompare != 0) return dayCompare;
        return (a['period'] ?? 0).compareTo(b['period'] ?? 0);
      });

      setState(() {
        _schedules = schedules;
      });
    } catch (e) {
      _showMessage('خطأ في تحميل الجدول: $e');
    }
  }

  Future<void> _loadTeacherClasses() async {
    if (_selectedTeacherId == null) return;

    try {
      final classes = await _dbService.getTeacherClasses(_selectedTeacherId!);
      setState(() {
        _teacherClasses = classes;
      });
    } catch (e) {
      _showMessage('خطأ في تحميل فصول المعلم: $e');
    }
  }

  int _getDayOrder(String? day) {
    const order = {
      'Sunday': 0,
      'Monday': 1,
      'Tuesday': 2,
      'Wednesday': 3,
      'Thursday': 4,
      'Friday': 5,
      'Saturday': 6,
    };
    return order[day] ?? 0;
  }

  String _getDayName(String? day) {
    final dayMap = {
      'Sunday': 'الأحد',
      'Monday': 'الاثنين',
      'Tuesday': 'الثلاثاء',
      'Wednesday': 'الأربعاء',
      'Thursday': 'الخميس',
      'Friday': 'الجمعة',
      'Saturday': 'السبت',
    };
    return dayMap[day] ?? day ?? '';
  }

  Future<void> _addSchedule() async {
    if (_selectedClassId == null ||
        _selectedTeacherId == null ||
        _selectedDay == null ||
        _selectedPeriod == null ||
        _selectedSubjectId == null) {
      _showMessage('يرجى ملء جميع الحقول', isError: true);
      return;
    }

    // التحقق من عدم وجود تعارض
    if (await _checkScheduleConflict()) {
      _showMessage('يوجد تعارض في الجدول في هذا الوقت', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _ensureConnection();

      /// إضافة الحصة
      await _dbService.addSchedule(
        _selectedClassId!,
        _selectedTeacherId!,
        _selectedSubjectId!,
        _selectedDay!,
        _selectedPeriod!,
      );

      /// ربط المدرس بالفصل إذا لم يكن مرتبطاً من قبل
      final teacher = _teachers.firstWhere((t) => t['id'] == _selectedTeacherId);
      final subjectName = teacher['subject'] as String;

      await _dbService.assignTeacherToClass(
        _selectedClassId!,
        _selectedTeacherId!,
        subjectName,
      );

      // Clear form
      setState(() {
        _selectedTeacherId = null;
        _selectedDay = null;
        _selectedPeriod = null;
        _selectedSubjectId = null;
      });

      await _loadSchedule();

      _showMessage('تم إضافة الحصة بنجاح', isError: false);

    } catch (e) {
      _showMessage('خطأ في إضافة الحصة: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<bool> _checkScheduleConflict() async {
    try {
      // التحقق من تعارض مع حصص أخرى لنفس الفصل
      final classConflict = await _dbService.executeQuery('''
        SELECT COUNT(*) as count FROM schedule 
        WHERE classId = $_selectedClassId 
        AND dayOfWeek = '$_selectedDay' 
        AND period = $_selectedPeriod
      ''');

      if (classConflict.isNotEmpty && (classConflict.first['count'] as int) > 0) {
        return true;
      }

      // التحقق من تعارض مع حصص أخرى لنفس المعلم
      final teacherConflict = await _dbService.executeQuery('''
        SELECT COUNT(*) as count FROM schedule 
        WHERE teacherId = $_selectedTeacherId 
        AND dayOfWeek = '$_selectedDay' 
        AND period = $_selectedPeriod
      ''');

      if (teacherConflict.isNotEmpty && (teacherConflict.first['count'] as int) > 0) {
        return true;
      }

      return false;
    } catch (e) {
      print('Error checking conflict: $e');
      return false;
    }
  }

  Future<void> _deleteSchedule(int scheduleId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل أنت متأكد من حذف هذه الحصة؟'),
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

      await _dbService.executeNonQuery('''
        DELETE FROM schedule WHERE id = $scheduleId
      ''');

      await _loadSchedule();

      _showMessage('تم حذف الحصة بنجاح', isError: false);

    } catch (e) {
      _showMessage('خطأ في حذف الحصة: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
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
          title: const Text('إدارة الجدول الدراسي'),
          backgroundColor: Colors.teal.shade700,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(icon: Icon(Icons.add), text: 'إضافة حصة'),
              Tab(icon: Icon(Icons.view_week), text: 'عرض الجدول'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadData,
              tooltip: 'تحديث',
            ),
          ],
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildAddScheduleTab(),
            _buildViewScheduleTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAddScheduleTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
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
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.red.shade700),
                    ),
                  ),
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
                children: [
                  const Row(
                    children: [
                      Icon(Icons.add, color: Colors.teal),
                      SizedBox(width: 8),
                      Text(
                        'إضافة حصة جديدة',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Class Dropdown
                  DropdownButtonFormField<int>(
                    value: _selectedClassId,
                    items: _classes.map((c) {
                      return DropdownMenuItem<int>(
                        value: c['id'],
                        child: Text('${c['name']} - ${c['gradeLevel']}'),
                      );
                    }).toList(),
                    onChanged: (v) {
                      setState(() => _selectedClassId = v);
                      if (v != null) _loadSchedule();
                    },
                    decoration: _inputDecoration('اختر الفصل', Icons.class_),
                  ),
                  const SizedBox(height: 15),

                  // Teacher Dropdown
                  DropdownButtonFormField<int>(
                    value: _selectedTeacherId,
                    items: _teachers.map((t) {
                      return DropdownMenuItem<int>(
                        value: t['id'],
                        child: Text('${t['name']} - ${t['subject']}'),
                      );
                    }).toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedTeacherId = v;
                        _selectedSubjectId = null;
                      });
                      if (v != null) {
                        _loadTeacherClasses();
                      }
                    },
                    decoration: _inputDecoration('اختر المعلم', Icons.person),
                  ),
                  const SizedBox(height: 15),

                  // Subject Dropdown (filtered by teacher)
                  DropdownButtonFormField<int>(
                    value: _selectedSubjectId,
                    items: _subjects.map((s) {
                      return DropdownMenuItem<int>(
                        value: s['id'],
                        child: Text(s['name']),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedSubjectId = v),
                    decoration: _inputDecoration('اختر المادة', Icons.book),
                  ),
                  const SizedBox(height: 15),

                  // Day Dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedDay,
                    items: _days.map((d) {
                      return DropdownMenuItem<String>(
                        value: d['en'],
                        child: Text(d['ar']!),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedDay = v),
                    decoration: _inputDecoration('اختر اليوم', Icons.calendar_today),
                  ),
                  const SizedBox(height: 15),

                  // Period Dropdown
                  DropdownButtonFormField<int>(
                    value: _selectedPeriod,
                    items: _periods.map((p) {
                      return DropdownMenuItem<int>(
                        value: p,
                        child: Text('الحصة $p'),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedPeriod = v),
                    decoration: _inputDecoration('اختر الحصة', Icons.schedule),
                  ),
                  const SizedBox(height: 25),

                  // Add Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _addSchedule,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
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
                        'إضافة حصة',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_teacherClasses.isNotEmpty) ...[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'فصول المعلم الحالية:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    ..._teacherClasses.map((c) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.check, color: Colors.green, size: 16),
                            const SizedBox(width: 8),
                            Text(c['name']),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildViewScheduleTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<int>(
                value: _selectedClassId,
                items: _classes.map((c) {
                  return DropdownMenuItem<int>(
                    value: c['id'],
                    child: Text('${c['name']} - ${c['gradeLevel']}'),
                  );
                }).toList(),
                onChanged: (v) {
                  setState(() => _selectedClassId = v);
                  if (v != null) _loadSchedule();
                },
                decoration: const InputDecoration(
                  labelText: 'اختر الفصل لعرض الجدول',
                  prefixIcon: Icon(Icons.class_),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),
        ),

        if (_selectedClassId == null)
          const Expanded(
            child: Center(
              child: Text('يرجى اختيار فصل لعرض الجدول'),
            ),
          )
        else if (_schedules.isEmpty)
          const Expanded(
            child: Center(
              child: Text('لا توجد حصص مسجلة لهذا الفصل'),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _schedules.length,
              itemBuilder: (context, index) {
                final schedule = _schedules[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: _getDayColor(schedule['dayOfWeek']).withOpacity(0.3),
                    ),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _getDayColor(schedule['dayOfWeek']).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          schedule['period'].toString(),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _getDayColor(schedule['dayOfWeek']),
                          ),
                        ),
                      ),
                    ),
                    title: Text(schedule['subject'] ?? ''),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('المعلم: ${schedule['teacher'] ?? ''}'),
                        Text('اليوم: ${_getDayName(schedule['dayOfWeek'])}'),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _deleteSchedule(schedule['id']),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Color _getDayColor(String? day) {
    switch (day) {
      case 'Sunday': return Colors.red;
      case 'Monday': return Colors.blue;
      case 'Tuesday': return Colors.green;
      case 'Wednesday': return Colors.orange;
      case 'Thursday': return Colors.purple;
      case 'Friday': return Colors.teal;
      case 'Saturday': return Colors.brown;
      default: return Colors.grey;
    }
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
    );
  }
}