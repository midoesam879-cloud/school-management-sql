// screens/student_screens/student_view_attendance.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_provider.dart';
import '../../services/sql_server_service.dart';
import 'package:intl/intl.dart';

class StudentViewAttendance extends StatefulWidget {
  const StudentViewAttendance({Key? key}) : super(key: key);

  @override
  State<StudentViewAttendance> createState() => _StudentViewAttendanceState();
}

class _StudentViewAttendanceState extends State<StudentViewAttendance> {
  final SqlServerService _dbService = SqlServerService();

  List<Map<String, dynamic>> _attendance = [];
  bool _isLoading = true;
  bool _isConnecting = false;
  String? _error;

  // فلاتر
  String _selectedFilter = 'الكل';
  final List<String> _filters = ['الكل', 'حاضر', 'غائب', 'متأخر', 'معذر'];

  // إحصائيات
  Map<String, int> _statistics = {
    'حاضر': 0,
    'غائب': 0,
    'متأخر': 0,
    'معذر': 0,
    'المجموع': 0,
  };

  @override
  void initState() {
    super.initState();
    _loadAttendance();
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

  Future<void> _loadAttendance() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await _ensureConnection();

      final auth = Provider.of<AuthProvider>(context, listen: false);
      final studentId = auth.currentUser?['id'];

      if (studentId == null) {
        setState(() {
          _error = 'لم يتم العثور على بيانات الطالب';
          _isLoading = false;
        });
        return;
      }

      final data = await _dbService.getStudentAttendance(studentId);

      // ترتيب تنازلي حسب التاريخ
      data.sort((a, b) {
        final dateA = DateTime.tryParse(a['date'] ?? '') ?? DateTime(1900);
        final dateB = DateTime.tryParse(b['date'] ?? '') ?? DateTime(1900);
        return dateB.compareTo(dateA);
      });

      _calculateStatistics(data);

      setState(() {
        _attendance = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'خطأ في تحميل بيانات الحضور: $e';
        _isLoading = false;
      });
    }
  }

  void _calculateStatistics(List<Map<String, dynamic>> data) {
    Map<String, int> stats = {
      'حاضر': 0,
      'غائب': 0,
      'متأخر': 0,
      'معذر': 0,
      'المجموع': data.length,
    };

    for (var record in data) {
      final status = record['status']?.toString() ?? '';
      if (stats.containsKey(status)) {
        stats[status] = (stats[status] ?? 0) + 1;
      }
    }

    setState(() {
      _statistics = stats;
    });
  }

  List<Map<String, dynamic>> _getFilteredAttendance() {
    if (_selectedFilter == 'الكل') {
      return _attendance;
    }
    return _attendance.where((a) => a['status'] == _selectedFilter).toList();
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'غير محدد';
    try {
      final date = DateTime.parse(dateStr);
      final formatter = DateFormat('yyyy/MM/dd');
      return formatter.format(date);
    } catch (e) {
      return dateStr;
    }
  }

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: _filters.map((filter) {
          final isSelected = _selectedFilter == filter;
          final count = _statistics[filter] ?? 0;

          return Padding(
            padding: const EdgeInsets.only(left: 8),
            child: FilterChip(
              label: Text('$filter ($count)'),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedFilter = filter;
                });
              },
              backgroundColor: Colors.grey.shade100,
              selectedColor: _getStatusColor(filter).withOpacity(0.2),
              checkmarkColor: _getStatusColor(filter),
              labelStyle: TextStyle(
                color: isSelected ? _getStatusColor(filter) : Colors.black,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'حاضر':
        return Colors.green;
      case 'غائب':
        return Colors.red;
      case 'متأخر':
        return Colors.orange;
      case 'معذر':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Widget _buildAttendanceChart() {
    final presentPercent = _statistics['المجموع']! > 0
        ? (_statistics['حاضر']! / _statistics['المجموع']! * 100).round()
        : 0;
    final absentPercent = _statistics['المجموع']! > 0
        ? (_statistics['غائب']! / _statistics['المجموع']! * 100).round()
        : 0;
    final latePercent = _statistics['المجموع']! > 0
        ? (_statistics['متأخر']! / _statistics['المجموع']! * 100).round()
        : 0;
    final excusedPercent = _statistics['المجموع']! > 0
        ? (_statistics['معذر']! / _statistics['المجموع']! * 100).round()
        : 0;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.blue.shade50, Colors.white],
          ),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.pie_chart, color: Colors.blue),
                SizedBox(width: 8),
                Text(
                  'تحليل الحضور',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // نسب الحضور
            _buildProgressBar('حاضر', _statistics['حاضر']!, presentPercent, Colors.green),
            _buildProgressBar('غائب', _statistics['غائب']!, absentPercent, Colors.red),
            _buildProgressBar('متأخر', _statistics['متأخر']!, latePercent, Colors.orange),
            _buildProgressBar('معذر', _statistics['معذر']!, excusedPercent, Colors.blue),

            const SizedBox(height: 15),

            // ملخص سريع
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.blue.shade100.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatCircle(
                    'نسبة\nالغياب',
                    '${100 - presentPercent}%',
                    Colors.red,
                  ),
                  Container(
                    height: 40,
                    width: 1,
                    color: Colors.grey.shade300,
                  ),
                  _buildStatCircle(
                    'نسبة\nالحضور',
                    '$presentPercent%',
                    Colors.green,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar(String label, int count, int percent, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 14),
              ),
              Text(
                '$count ($percent%)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: percent / 100,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCircle(String label, String value, Color color) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.2),
            border: Border.all(color: color, width: 2),
          ),
          child: Center(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10),
        ),
      ],
    );
  }

  Widget _buildSummary() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.summarize, color: Colors.blue),
                SizedBox(width: 8),
                Text(
                  'ملخص الحضور',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 15),

            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              childAspectRatio: 2.5,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              children: [
                _buildSummaryItem('إجمالي الحصص', _statistics['المجموع']!.toString(), Colors.blue),
                _buildSummaryItem('حاضر', _statistics['حاضر']!.toString(), Colors.green),
                _buildSummaryItem('غائب', _statistics['غائب']!.toString(), Colors.red),
                _buildSummaryItem('متأخر', _statistics['متأخر']!.toString(), Colors.orange),
                _buildSummaryItem('معذر', _statistics['معذر']!.toString(), Colors.purple),
                _buildSummaryItem(
                  'نسبة الحضور',
                  _statistics['المجموع']! > 0
                      ? '${(_statistics['حاضر']! / _statistics['المجموع']! * 100).toStringAsFixed(1)}%'
                      : '0%',
                  Colors.green,
                  big: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color color, {bool big = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: big ? 12 : 11,
              color: Colors.grey.shade700,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: big ? 14 : 12,
              color: color,
            ),
          ),
        ],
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

    return RefreshIndicator(
      onRefresh: _loadAttendance,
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
                  colors: [Colors.orange.shade400, Colors.orange.shade700],
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الحضور والغياب',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'سجل حضورك وغيابك في جميع المواد',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white70,
                    ),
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
                      onPressed: _loadAttendance,
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              )
            else if (_attendance.isEmpty)
                Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 60,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'لا توجد سجلات حضور',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  children: [
                    // تحليل الحضور
                    _buildAttendanceChart(),

                    const SizedBox(height: 20),

                    // ملخص سريع
                    _buildSummary(),

                    const SizedBox(height: 20),

                    // فلاتر
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.filter_list, color: Colors.orange),
                          const SizedBox(width: 8),
                          const Text(
                            'تصفية حسب:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: _buildFilterChips()),
                        ],
                      ),
                    ),

                    const SizedBox(height: 15),

                    // قائمة سجلات الحضور
                    const Row(
                      children: [
                        Icon(Icons.list, color: Colors.orange),
                        SizedBox(width: 8),
                        Text(
                          'سجل الحضور',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),

                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _getFilteredAttendance().length,
                      itemBuilder: (context, index) {
                        final record = _getFilteredAttendance()[index];

                        final status = record['status']?.toString() ?? 'غير مسجل';
                        final subject = record['subject']?.toString() ?? 'غير معروف';
                        final teacher = record['teacher']?.toString() ?? 'غير معروف';
                        final dateStr = _formatDate(record['date']?.toString());

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: _getStatusColor(status).withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: _getStatusColor(status).withOpacity(0.05),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                // أيقونة الحالة
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(status).withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    _getStatusIcon(status),
                                    color: _getStatusColor(status),
                                    size: 28,
                                  ),
                                ),

                                const SizedBox(width: 15),

                                // تفاصيل
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        subject,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(Icons.calendar_today, size: 12),
                                          const SizedBox(width: 4),
                                          Text(
                                            dateStr,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          const Icon(Icons.person, size: 12),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              'المعلم: $teacher',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                // شارة الحالة
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(status),
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _getStatusColor(status).withOpacity(0.3),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    status,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
          ],
        ),
      ),
    );
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'حاضر':
        return Icons.check_circle;
      case 'غائب':
        return Icons.cancel;
      case 'متأخر':
        return Icons.access_time;
      case 'معذر':
        return Icons.medical_services;
      default:
        return Icons.help;
    }
  }
}