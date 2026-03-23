// screens/admin_screens/admin_dashboard.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_provider.dart';
import '../../services/sql_server_service.dart';
import 'login_screen.dart'; // تعديل المسار
import 'admin_add_teacher.dart';
import 'admin_add_student.dart';
import 'admin_add_class.dart';
import 'admin_manage_schedule.dart';
import 'admin_social_worker_dashboard.dart';
import 'admin_head_teacher_dashboard.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({Key? key}) : super(key: key);

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  final SqlServerService _dbService = SqlServerService();

  bool _isConnecting = false;
  bool _isLoading = false;
  String? _errorMessage;

  // Statistics
  Map<String, int> _statistics = {
    'teachers': 0,
    'students': 0,
    'classes': 0,
    'subjects': 0,
    'headTeachers': 0,
  };

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );
    _animationController.forward();

    _loadStatistics();
  }

  @override
  void dispose() {
    _animationController.dispose();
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

  Future<void> _loadStatistics() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _ensureConnection();

      final teachers = await _dbService.getAllTeachers();
      final students = await _dbService.getAllStudents();
      final classes = await _dbService.getAllClasses();
      final subjects = await _dbService.getAllSubjects();

      // Get head teachers count
      final headTeachers = await _dbService.executeQuery('''
        SELECT COUNT(*) as count FROM head_teachers
      ''');

      setState(() {
        _statistics = {
          'teachers': teachers.length,
          'students': students.length,
          'classes': classes.length,
          'subjects': subjects.length,
          'headTeachers': headTeachers.isNotEmpty ? headTeachers.first['count'] as int : 0,
        };
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في تحميل الإحصائيات: $e';
        _isLoading = false;
      });
    }
  }

  void _logout() {
    context.read<AuthProvider>().logout();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => LoginScreen()), // إزالة const
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isConnecting) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('لوحة تحكم المدير'),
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

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('لوحة تحكم المدير'),
          centerTitle: true,
          backgroundColor: Colors.blue.shade700,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadStatistics,
              tooltip: 'تحديث',
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: _logout,
              tooltip: 'تسجيل الخروج',
            ),
          ],
        ),
        drawer: _buildDrawer(),
        body: _buildContent(),
        bottomNavigationBar: _buildBottomNavBar(),
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return BottomNavigationBar(
      currentIndex: _selectedIndex,
      onTap: (index) {
        if (index <= 5) {
          setState(() => _selectedIndex = index);
        }
      },
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      selectedItemColor: Colors.blue.shade700,
      unselectedItemColor: Colors.grey.shade600,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
        BottomNavigationBarItem(icon: Icon(Icons.person_add), label: 'معلم'),
        BottomNavigationBarItem(icon: Icon(Icons.school), label: 'طالب'),
        BottomNavigationBarItem(icon: Icon(Icons.class_), label: 'فصل'),
        BottomNavigationBarItem(icon: Icon(Icons.schedule), label: 'جدول'),
        BottomNavigationBarItem(icon: Icon(Icons.people), label: 'أخصائي'),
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
            child: Consumer<AuthProvider>(
              builder: (_, auth, __) {
                return Column(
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
                    Text(
                      'مرحبًا ${auth.currentUser?['fullName'] ?? 'المدير'}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'الإصدار 2.0.0',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 12,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          _buildDrawerItem(0, Icons.dashboard, 'الصفحة الرئيسية'),
          _buildDrawerItem(1, Icons.person_add, 'إضافة معلم'),
          _buildDrawerItem(2, Icons.school, 'إضافة طالب'),
          _buildDrawerItem(3, Icons.class_, 'إضافة فصل'),
          _buildDrawerItem(4, Icons.schedule, 'إدارة الجدول'),
          const Divider(),
          _buildDrawerItem(5, Icons.people, 'لوحة الأخصائي الاجتماعي'),
          _buildDrawerItem(6, Icons.star, 'رؤساء المواد'),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings, color: Colors.grey),
            title: const Text('الإعدادات'),
            onTap: () {
              Navigator.pop(context);
              _showSettingsDialog();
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
            onTap: _logout,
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
        setState(() => _selectedIndex = index);
        Navigator.pop(context);
      },
    );
  }

  Widget _buildContent() {
    if (_errorMessage != null && _selectedIndex == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 60, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadStatistics,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }

    switch (_selectedIndex) {
      case 1:
        return const AdminAddTeacher();
      case 2:
        return const AdminAddStudent();
      case 3:
        return const AdminAddClass();
      case 4:
        return const AdminManageSchedule();
      case 5:
        return const AdminSocialWorkerDashboard();
      case 6:
        return const AdminHeadTeacherDashboard();
      default:
        return _buildHomePage();
    }
  }

  Widget _buildHomePage() {
    return RefreshIndicator(
      onRefresh: _loadStatistics,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Welcome Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.blue.shade400, Colors.blue.shade700],
                  ),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blue.shade200,
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Consumer<AuthProvider>(
                  builder: (_, auth, __) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'مرحبًا بك في نظام إدارة المدرسة',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'آخر تحديث: ${DateTime.now().toString().split(' ')[0]}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 25),

              // Statistics Grid
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.2,
                  children: [
                    _buildStatCard('المعلمون', _statistics['teachers']!, Icons.person, Colors.blue),
                    _buildStatCard('الطلاب', _statistics['students']!, Icons.school, Colors.green),
                    _buildStatCard('الفصول', _statistics['classes']!, Icons.class_, Colors.orange),
                    _buildStatCard('المواد', _statistics['subjects']!, Icons.book, Colors.purple),
                    _buildStatCard('رؤساء المواد', _statistics['headTeachers']!, Icons.star, Colors.amber),
                    _buildStatCard('إجمالي',
                        _statistics.values.reduce((a, b) => a + b),
                        Icons.analytics,
                        Colors.teal
                    ),
                  ],
                ),

              const SizedBox(height: 25),

              // Quick Actions
              const Text(
                'إجراءات سريعة',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 15),

              _buildQuickActionButton(
                icon: Icons.person_add,
                label: 'إضافة معلم',
                color: Colors.blue,
                index: 1,
              ),

              const SizedBox(height: 10),

              _buildQuickActionButton(
                icon: Icons.school,
                label: 'إضافة طالب',
                color: Colors.green,
                index: 2,
              ),

              const SizedBox(height: 10),

              _buildQuickActionButton(
                icon: Icons.class_,
                label: 'إضافة فصل',
                color: Colors.orange,
                index: 3,
              ),

              const SizedBox(height: 10),

              _buildQuickActionButton(
                icon: Icons.schedule,
                label: 'إدارة الجدول',
                color: Colors.purple,
                index: 4,
              ),

              const SizedBox(height: 20),

              // Recent Activity (mock data)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.history, color: Colors.blue),
                          SizedBox(width: 8),
                          Text(
                            'آخر النشاطات',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      _buildActivityItem('تم إضافة معلم جديد', 'منذ 5 دقائق'),
                      _buildActivityItem('تم تحديث الجدول', 'منذ ساعة'),
                      _buildActivityItem('تم إضافة 3 طلاب جدد', 'منذ ساعتين'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, int count, IconData icon, Color color) {
    return Container(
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
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 24,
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

  Widget _buildQuickActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required int index,
  }) {
    return ElevatedButton.icon(
      onPressed: () {
        setState(() => _selectedIndex = index);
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

  Widget _buildActivityItem(String activity, String time) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Colors.blue,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity,
                  style: const TextStyle(fontSize: 14),
                ),
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الإعدادات'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.language),
              title: Text('اللغة'),
              subtitle: Text('العربية'),
            ),
            ListTile(
              leading: Icon(Icons.notifications),
              title: Text('الإشعارات'),
              subtitle: Text('مفعلة'),
            ),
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
            Text('الإصدار 2.0.0'),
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
}