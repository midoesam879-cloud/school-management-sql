// screens/student_screens/student_dashboard.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_provider.dart';
import '../../services/sql_server_service.dart';
import 'login_screen.dart'; // تعديل المسار
import 'student_view_schedule.dart';
import 'student_view_grades.dart';
import 'student_view_attendance.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({Key? key}) : super(key: key);

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  int _selectedIndex = 0;
  final SqlServerService _dbService = SqlServerService();

  Map<String, dynamic>? _classInfo;
  Map<String, dynamic>? _studentInfo;
  Map<String, dynamic>? _statistics;

  bool _isLoading = false;
  bool _isConnecting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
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

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await _ensureConnection();

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final student = authProvider.currentUser;
      final classId = student?['classId'];
      final studentId = student?['id'];

      if (studentId != null) {
        _studentInfo = student;
      }

      if (classId != null && classId != 0) {
        // جلب معلومات الفصل
        final classes = await _dbService.getAllClasses();
        final classInfo = classes.firstWhere(
              (c) => c['id'] == classId,
          orElse: () => {},
        );

        // جلب إحصائيات الطالب
        final grades = await _dbService.getStudentGrades(studentId!);
        final attendance = await _dbService.getStudentAttendance(studentId);

        // حساب الإحصائيات
        final average = grades.isEmpty
            ? 0.0
            : grades.fold<double>(0, (sum, g) => sum + (g['grade'] as num).toDouble()) / grades.length;

        final present = attendance.where((a) => a['status'] == 'حاضر').length;
        final total = attendance.length;
        final attendanceRate = total == 0 ? 0.0 : (present / total * 100);

        setState(() {
          _classInfo = classInfo;
          _statistics = {
            'gradesCount': grades.length,
            'average': average,
            'attendanceCount': attendance.length,
            'presentCount': present,
            'attendanceRate': attendanceRate,
          };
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
        _error = 'خطأ في تحميل البيانات: $e';
        _isLoading = false;
      });
    }
  }

  Future<bool> _onWillPop() async {
    if (_selectedIndex != 0) {
      setState(() {
        _selectedIndex = 0;
      });
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (_isConnecting) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('لوحة تحكم الطالب'),
          centerTitle: true,
          backgroundColor: Colors.blue.shade700,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('جاري الاتصال بقاعدة البيانات...'),
            ],
          ),
        ),
      );
    }

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('لوحة تحكم الطالب'),
            centerTitle: true,
            backgroundColor: Colors.blue.shade700,
            elevation: 0,
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadDashboardData,
                tooltip: 'تحديث',
              ),
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: () {
                  Provider.of<AuthProvider>(context, listen: false).logout();
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => LoginScreen()), // إزالة const
                  );
                },
                tooltip: 'تسجيل الخروج',
              ),
            ],
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _buildContent(),
          drawer: _buildDrawer(),
          bottomNavigationBar: _buildBottomNavigationBar(),
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return BottomNavigationBar(
      currentIndex: _selectedIndex,
      onTap: (index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      selectedItemColor: Colors.blue.shade700,
      unselectedItemColor: Colors.grey.shade600,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.dashboard),
          label: 'الرئيسية',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.schedule),
          label: 'الجدول',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.grade),
          label: 'الدرجات',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.check_circle),
          label: 'الحضور',
        ),
      ],
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.blue.shade600, Colors.blue.shade800],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Text(
                  'نظام إدارة المدرسة',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Consumer<AuthProvider>(
                  builder: (context, authProvider, _) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'مرحبا ${authProvider.currentUser?['name'] ?? 'الطالب'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'الصف: ${authProvider.currentUser?['gradeLevel'] ?? 'N/A'}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          _buildDrawerItem(0, Icons.dashboard, 'الصفحة الرئيسية'),
          _buildDrawerItem(1, Icons.schedule, 'الجدول الدراسي'),
          _buildDrawerItem(2, Icons.grade, 'الدرجات'),
          _buildDrawerItem(3, Icons.check_circle, 'الحضور والغياب'),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.refresh, color: Colors.blue),
            title: const Text('تحديث البيانات'),
            onTap: () {
              Navigator.pop(context);
              _loadDashboardData();
            },
          ),
          ListTile(
            leading: const Icon(Icons.info, color: Colors.grey),
            title: const Text('حول التطبيق'),
            onTap: () {
              Navigator.pop(context);
              _showAboutDialog();
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              'تسجيل الخروج',
              style: TextStyle(color: Colors.red),
            ),
            onTap: () {
              Provider.of<AuthProvider>(context, listen: false).logout();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => LoginScreen()), // إزالة const
              );
            },
          ),
        ],
      ),
    );
  }

  ListTile _buildDrawerItem(int index, IconData icon, String label) {
    return ListTile(
      leading: Icon(
        icon,
        color: _selectedIndex == index ? Colors.blue.shade700 : Colors.grey.shade600,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: _selectedIndex == index ? Colors.blue.shade700 : Colors.black,
          fontWeight: _selectedIndex == index ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      selected: _selectedIndex == index,
      selectedTileColor: Colors.blue.shade50,
      onTap: () {
        setState(() {
          _selectedIndex = index;
        });
        Navigator.pop(context);
      },
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حول التطبيق'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('نظام إدارة المدرسة'),
            SizedBox(height: 8),
            Text('إصدار الطالب 1.0.0'),
            SizedBox(height: 16),
            Text('جميع الحقوق محفوظة © 2024'),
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

  Widget _buildContent() {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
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
              onPressed: _loadDashboardData,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }

    switch (_selectedIndex) {
      case 0:
        return _buildHomePage();
      case 1:
        return const StudentViewSchedule();
      case 2:
        return const StudentViewGrades();
      case 3:
        return const StudentViewAttendance();
      default:
        return _buildHomePage();
    }
  }

  Widget _buildHomePage() {
    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // بطاقة الترحيب
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.purple.shade400, Colors.purple.shade700],
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.purple.shade200,
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Consumer<AuthProvider>(
                    builder: (context, authProvider, _) {
                      return Text(
                        'مرحبا ${authProvider.currentUser?['name'] ?? 'الطالب'}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 5),
                  Consumer<AuthProvider>(
                    builder: (context, authProvider, _) {
                      return Text(
                        'الصف: ${authProvider.currentUser?['gradeLevel'] ?? 'N/A'}',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            // بطاقات الإحصائيات
            if (_statistics != null) ...[
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'المعدل',
                      _statistics!['average']?.toStringAsFixed(1) ?? '0.0',
                      Icons.grade,
                      Colors.green,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatCard(
                      'نسبة الحضور',
                      '${_statistics!['attendanceRate']?.toStringAsFixed(1) ?? '0'}%',
                      Icons.check_circle,
                      Colors.orange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'المواد',
                      _statistics!['gradesCount'].toString(),
                      Icons.menu_book,
                      Colors.blue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatCard(
                      'أيام الحضور',
                      _statistics!['presentCount'].toString(),
                      Icons.calendar_today,
                      Colors.purple,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 25),
            ],

            // معلومات الفصل
            if (_classInfo != null && _classInfo!.isNotEmpty)
              Card(
                elevation: 5,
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
                          Icon(Icons.class_, color: Colors.blue),
                          SizedBox(width: 8),
                          Text(
                            'معلومات فصلك',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      _buildInfoRow('اسم الفصل', _classInfo?['name'] ?? 'N/A'),
                      const SizedBox(height: 10),
                      _buildInfoRow('الصف الدراسي', _classInfo?['gradeLevel'] ?? 'N/A'),
                      const SizedBox(height: 10),
                      _buildInfoRow('السعة', '${_classInfo?['capacity'] ?? 'N/A'} طالب'),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 25),

            // الإجراءات السريعة
            const Row(
              children: [
                Icon(Icons.speed, color: Colors.purple),
                SizedBox(width: 8),
                Text(
                  'الإجراءات السريعة',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),

            _buildQuickActionButton(
              index: 1,
              icon: Icons.schedule,
              label: 'عرض الجدول الدراسي',
              color: Colors.blue.shade700,
            ),

            const SizedBox(height: 10),

            _buildQuickActionButton(
              index: 2,
              icon: Icons.grade,
              label: 'عرض الدرجات',
              color: Colors.green.shade700,
            ),

            const SizedBox(height: 10),

            _buildQuickActionButton(
              index: 3,
              icon: Icons.check_circle,
              label: 'عرض الحضور والغياب',
              color: Colors.orange.shade700,
            ),

            const SizedBox(height: 20),

            // نصائح سريعة
            Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    Icon(Icons.tips_and_updates, color: Colors.amber.shade800),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'يمكنك متابعة درجاتك وحضورك من خلال القائمة الجانبية',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade700,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey.shade700,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionButton({
    required int index,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return ElevatedButton.icon(
      onPressed: () {
        setState(() {
          _selectedIndex = index;
        });
      },
      icon: Icon(icon),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 15),
        backgroundColor: color,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        elevation: 3,
      ),
    );
  }
}