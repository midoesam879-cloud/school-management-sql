// screens/student_screens/student_view_grades.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_provider.dart';
import '../../services/sql_server_service.dart';

class StudentViewGrades extends StatefulWidget {
  const StudentViewGrades({Key? key}) : super(key: key);

  @override
  State<StudentViewGrades> createState() => _StudentViewGradesState();
}

class _StudentViewGradesState extends State<StudentViewGrades> {
  final SqlServerService _dbService = SqlServerService();
  List<Map<String, dynamic>> _grades = [];
  bool _isLoading = true;
  bool _isConnecting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadGrades();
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

  Future<void> _loadGrades() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await _ensureConnection();

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final studentId = authProvider.currentUser?['id'];

      if (studentId != null) {
        final grades = await _dbService.getStudentGrades(studentId);

        // ترتيب الدرجات حسب المادة
        grades.sort((a, b) => (a['subject'] ?? '').compareTo(b['subject'] ?? ''));

        setState(() {
          _grades = grades;
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'لم يتم العثور على بيانات الطالب';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'خطأ في تحميل الدرجات: $e';
        _isLoading = false;
      });
    }
  }

  double _calculateAverage() {
    if (_grades.isEmpty) return 0;

    final sum = _grades.fold<double>(
      0,
          (sum, grade) => sum + (grade['grade'] as num).toDouble(),
    );

    return sum / _grades.length;
  }

  int _getGradeCountByRange(double min, double max) {
    return _grades.where((grade) {
      final g = (grade['grade'] as num).toDouble();
      return g >= min && g <= max;
    }).length;
  }

  Map<String, int> _getSubjectStatistics() {
    Map<String, int> stats = {};
    for (var grade in _grades) {
      final subject = grade['subject'] ?? '';
      stats[subject] = (stats[subject] ?? 0) + 1;
    }
    return stats;
  }

  Widget _buildSummaryCard() {
    final average = _calculateAverage();
    final excellentCount = _getGradeCountByRange(90, 100);
    final veryGoodCount = _getGradeCountByRange(80, 89.99);
    final goodCount = _getGradeCountByRange(70, 79.99);
    final passCount = _getGradeCountByRange(60, 69.99);
    final failCount = _getGradeCountByRange(0, 59.99);

    return Card(
      elevation: 5,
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
                Icon(Icons.analytics, color: Colors.blue),
                SizedBox(width: 8),
                Text(
                  'ملخص الدرجات',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textDirection: TextDirection.rtl,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // المعدل العام
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: _getGradeColor(average).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _getGradeColor(average)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'المعدل العام:',
                    style: TextStyle(fontSize: 16),
                  ),
                  Row(
                    children: [
                      Text(
                        average.toStringAsFixed(2),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: _getGradeColor(average),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'من 100',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // إحصائيات الدرجات
            const Text(
              'توزيع الدرجات:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 10),

            _buildStatItem('ممتاز (90-100)', excellentCount, Colors.green),
            _buildStatItem('جيد جداً (80-89.99)', veryGoodCount, Colors.blue),
            _buildStatItem('جيد (70-79.99)', goodCount, Colors.orange),
            _buildStatItem('مقبول (60-69.99)', passCount, Colors.purple),
            _buildStatItem('ضعيف (أقل من 60)', failCount, Colors.red),

            const SizedBox(height: 15),

            // إحصائيات المواد
            if (_grades.isNotEmpty) ...[
              const Divider(),
              const SizedBox(height: 10),
              const Text(
                'المواد:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 10),
              ..._getSubjectStatistics().entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(entry.key),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${entry.value} درجة',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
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
      onRefresh: _loadGrades,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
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
                  colors: [Colors.green.shade400, Colors.green.shade700],
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الدرجات',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'عرض جميع الدرجات المسجلة',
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
                      onPressed: _loadGrades,
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              )
            else if (_grades.isEmpty)
                Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.grade,
                        size: 60,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'لا توجد درجات مسجلة',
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
                    // بطاقة الملخص
                    _buildSummaryCard(),

                    const SizedBox(height: 20),

                    // قائمة الدرجات
                    const Row(
                      children: [
                        Icon(Icons.list, color: Colors.blue),
                        SizedBox(width: 8),
                        Text(
                          'قائمة الدرجات',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),

                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _grades.length,
                      itemBuilder: (context, index) {
                        final grade = _grades[index];
                        final gradeValue = (grade['grade'] as num).toDouble();

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: _getGradeColor(gradeValue).withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: InkWell(
                            onTap: () {
                              _showGradeDetails(grade);
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: _getGradeColor(gradeValue).withOpacity(0.05),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  // أيقونة المادة
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: _getGradeColor(gradeValue).withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.menu_book,
                                      color: _getGradeColor(gradeValue),
                                      size: 28,
                                    ),
                                  ),

                                  const SizedBox(width: 15),

                                  // تفاصيل المادة
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          grade['subject'] ?? 'غير معروف',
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
                                                'المعلم: ${grade['teacher'] ?? 'غير معروف'}',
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

                                  // الدرجة
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 15,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _getGradeColor(gradeValue),
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _getGradeColor(gradeValue).withOpacity(0.3),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          gradeValue.toStringAsFixed(1),
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const Text(
                                          'درجة',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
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

  void _showGradeDetails(Map<String, dynamic> grade) {
    final gradeValue = (grade['grade'] as num).toDouble();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(grade['subject'] ?? ''),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _getGradeColor(gradeValue).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  gradeValue.toStringAsFixed(1),
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: _getGradeColor(gradeValue),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _buildDetailRow('المادة', grade['subject'] ?? ''),
            _buildDetailRow('الدرجة', gradeValue.toStringAsFixed(1)),
            _buildDetailRow('التقدير', _getGradeText(gradeValue)),
            const Divider(),
            _buildDetailRow('المعلم', grade['teacher'] ?? ''),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label:',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(value),
        ],
      ),
    );
  }

  String _getGradeText(double grade) {
    if (grade >= 90) return 'ممتاز';
    if (grade >= 80) return 'جيد جداً';
    if (grade >= 70) return 'جيد';
    if (grade >= 60) return 'مقبول';
    return 'ضعيف';
  }

  Color _getGradeColor(double grade) {
    if (grade >= 90) return Colors.green;
    if (grade >= 80) return Colors.blue;
    if (grade >= 70) return Colors.orange;
    if (grade >= 60) return Colors.purple;
    return Colors.red;
  }
}