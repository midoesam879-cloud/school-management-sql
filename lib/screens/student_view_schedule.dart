// screens/student_screens/student_view_schedule.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_provider.dart';
import '../../services/sql_server_service.dart';

class StudentViewSchedule extends StatefulWidget {
  const StudentViewSchedule({Key? key}) : super(key: key);

  @override
  State<StudentViewSchedule> createState() => _StudentViewScheduleState();
}

class _StudentViewScheduleState extends State<StudentViewSchedule> {
  final SqlServerService _dbService = SqlServerService();
  List<Map<String, dynamic>> _schedule = [];
  bool _isLoading = true;
  bool _isConnecting = false;
  String? _error;

  // أيام الأسبوع بالعربية
  final Map<String, String> _dayNames = {
    'Monday': 'الاثنين',
    'Tuesday': 'الثلاثاء',
    'Wednesday': 'الأربعاء',
    'Thursday': 'الخميس',
    'Friday': 'الجمعة',
    'Saturday': 'السبت',
    'Sunday': 'الأحد',
  };

  // ترتيب أيام الأسبوع
  final List<String> _dayOrder = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  @override
  void initState() {
    super.initState();
    _loadSchedule();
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

  Future<void> _loadSchedule() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await _ensureConnection();

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final classId = authProvider.currentUser?['classId'];

      if (classId != null && classId != 0) {
        final schedule = await _dbService.getClassSchedule(classId);

        // ترتيب الجدول حسب اليوم ورقم الحصة
        schedule.sort((a, b) {
          final dayCompare = _dayOrder.indexOf(a['dayOfWeek'] ?? '')
              .compareTo(_dayOrder.indexOf(b['dayOfWeek'] ?? ''));
          if (dayCompare != 0) return dayCompare;
          return (a['period'] ?? 0).compareTo(b['period'] ?? 0);
        });

        setState(() {
          _schedule = schedule;
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'لم يتم تحديد فصل للطالب';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'خطأ في تحميل الجدول: $e';
        _isLoading = false;
      });
    }
  }

  // تجميع الحصص حسب اليوم
  Map<String, List<Map<String, dynamic>>> _groupByDay() {
    Map<String, List<Map<String, dynamic>>> grouped = {};

    for (var item in _schedule) {
      final day = item['dayOfWeek'] ?? '';
      if (!grouped.containsKey(day)) {
        grouped[day] = [];
      }
      grouped[day]!.add(item);
    }

    // ترتيب الحصص داخل كل يوم حسب رقم الحصة
    grouped.forEach((day, items) {
      items.sort((a, b) => (a['period'] ?? 0).compareTo(b['period'] ?? 0));
    });

    return grouped;
  }

  String _getDayName(String day) {
    return _dayNames[day] ?? day;
  }

  Color _getDayColor(String day) {
    switch (day) {
      case 'Friday':
        return Colors.green;
      case 'Saturday':
        return Colors.orange;
      default:
        return Colors.blue;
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

    return RefreshIndicator(
      onRefresh: _loadSchedule,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // عنوان الصفحة
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Colors.blue.shade400, Colors.blue.shade700],
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الجدول الدراسي',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'عرض الحصص الأسبوعية',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white70,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 60,
                      color: Colors.red.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _loadSchedule,
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              )
            else if (_schedule.isEmpty)
                Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 60,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'لا توجد حصص مسجلة',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                _buildScheduleView(),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleView() {
    final groupedByDay = _groupByDay();

    // ترتيب الأيام
    final sortedDays = groupedByDay.keys.toList()
      ..sort((a, b) => _dayOrder.indexOf(a).compareTo(_dayOrder.indexOf(b)));

    return Column(
      children: sortedDays.map((day) {
        final daySchedules = groupedByDay[day]!;
        return _buildDaySection(day, daySchedules);
      }).toList(),
    );
  }

  Widget _buildDaySection(String day, List<Map<String, dynamic>> schedules) {
    final dayColor = _getDayColor(day);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // عنوان اليوم
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: dayColor.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.circular(10),
              ),
              border: Border.all(color: dayColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: dayColor,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    schedules.length.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _getDayName(day),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: dayColor,
                  ),
                ),
              ],
            ),
          ),

          // حصص اليوم
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade200),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(10),
                bottomRight: Radius.circular(10),
              ),
            ),
            child: Column(
              children: schedules.map((item) {
                return _buildScheduleItem(item, dayColor);
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleItem(Map<String, dynamic> item, Color dayColor) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: Row(
        children: [
          // رقم الحصة
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: dayColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: dayColor.withOpacity(0.3)),
            ),
            child: Center(
              child: Text(
                '${item['period'] ?? '-'}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: dayColor,
                ),
              ),
            ),
          ),

          const SizedBox(width: 15),

          // تفاصيل الحصة
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['subject'] ?? 'غير معروف',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 14,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'أ. ${item['teacher'] ?? 'غير معروف'}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                        ),
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // رمز المادة
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: dayColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.menu_book,
              size: 20,
              color: dayColor,
            ),
          ),
        ],
      ),
    );
  }
}