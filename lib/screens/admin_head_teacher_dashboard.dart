// screens/admin_screens/admin_head_teacher_dashboard.dart
import 'package:flutter/material.dart';
import '../../services/sql_server_service.dart';

class AdminHeadTeacherDashboard extends StatefulWidget {
  const AdminHeadTeacherDashboard({Key? key}) : super(key: key);

  @override
  State<AdminHeadTeacherDashboard> createState() =>
      _AdminHeadTeacherDashboardState();
}

class _AdminHeadTeacherDashboardState extends State<AdminHeadTeacherDashboard> with SingleTickerProviderStateMixin {
  final SqlServerService _dbService = SqlServerService();

  List<Map<String, dynamic>> _teachers = [];
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _headTeachers = [];

  int? _selectedTeacherId;
  String? _selectedSubject;
  String? _selectedSubjectName;

  bool _isLoading = false;
  bool _isConnecting = false;
  String? _errorMessage;
  String? _successMessage;

  late TabController _tabController;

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

      final teachers = await _dbService.getAllTeachers();
      final subjects = await _dbService.getAllSubjects();
      final headTeachers = await _dbService.executeQuery('''
        SELECT t.*, s.name as subject_name, h.assigned_date
        FROM teachers t
        JOIN head_teachers h ON t.id = h.teacher_id
        JOIN subjects s ON h.subject_id = s.id
        WHERE t.isHead = 1
        ORDER BY s.name
      ''');

      setState(() {
        _teachers = teachers;
        _subjects = subjects;
        _headTeachers = headTeachers;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في تحميل البيانات: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _assignHeadTeacher() async {
    if (_selectedTeacherId == null || _selectedSubject == null) {
      _showMessage('يرجى اختيار معلم ومادة', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      await _ensureConnection();

      // التحقق من عدم وجود رئيس مادة لنفس المادة
      final existingHead = await _dbService.executeQuery('''
        SELECT * FROM head_teachers WHERE subject_id = $_selectedSubject
      ''');

      if (existingHead.isNotEmpty) {
        setState(() {
          _errorMessage = 'يوجد رئيس مادة بالفعل لهذه المادة';
          _isLoading = false;
        });
        return;
      }

      // تعيين المعلم كرئيس مادة
      await _dbService.executeNonQuery('''
        INSERT INTO head_teachers (teacher_id, subject_id, assigned_date)
        VALUES ($_selectedTeacherId, $_selectedSubject, GETDATE())
      ''');

      // تحديث حقل isHead في جدول teachers
      await _dbService.executeNonQuery('''
        UPDATE teachers SET isHead = 1 WHERE id = $_selectedTeacherId
      ''');

      setState(() {
        _successMessage = 'تم تعيين رئيس المادة بنجاح';
        _selectedTeacherId = null;
        _selectedSubject = null;
        _selectedSubjectName = null;
      });

      await _loadData();

      // التبديل إلى تبويب العرض
      _tabController.animateTo(1);

    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في تعيين رئيس المادة: $e';
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _removeHeadTeacher(int teacherId, int subjectId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الإزالة'),
        content: const Text('هل أنت متأكد من إزالة رئيس المادة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('إزالة'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      await _ensureConnection();

      // حذف من جدول head_teachers
      await _dbService.executeNonQuery('''
        DELETE FROM head_teachers 
        WHERE teacher_id = $teacherId AND subject_id = $subjectId
      ''');

      // تحديث حقل isHead في جدول teachers
      await _dbService.executeNonQuery('''
        UPDATE teachers SET isHead = 0 
        WHERE id = $teacherId AND NOT EXISTS (
          SELECT 1 FROM head_teachers WHERE teacher_id = $teacherId
        )
      ''');

      await _loadData();

      _showMessage('تم إزالة رئيس المادة بنجاح', isError: false);

    } catch (e) {
      _showMessage('خطأ في إزالة رئيس المادة: $e');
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
          title: const Text('لوحة رؤساء المواد'),
          backgroundColor: Colors.indigo.shade700,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(icon: Icon(Icons.add), text: 'تعيين'),
              Tab(icon: Icon(Icons.list), text: 'عرض الكل'),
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
            _buildAssignTab(),
            _buildHeadTeachersListTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAssignTab() {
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
                  Expanded(
                    child: Text(
                      _successMessage!,
                      style: TextStyle(color: Colors.green.shade700),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _successMessage = null),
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
                      Icon(Icons.person_add, color: Colors.indigo),
                      SizedBox(width: 8),
                      Text(
                        'تعيين رئيس مادة جديد',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Teacher Dropdown
                  DropdownButtonFormField<int>(
                    value: _selectedTeacherId,
                    items: _teachers
                        .where((t) => (t['isHead'] ?? 0) == 0) // فقط المعلمين غير رؤساء
                        .map<DropdownMenuItem<int>>(
                          (teacher) => DropdownMenuItem<int>(
                        value: teacher['id'] as int,
                        child: Text('${teacher['name']} - ${teacher['subject']}'),
                      ),
                    )
                        .toList(),
                    onChanged: (value) {
                      setState(() => _selectedTeacherId = value);
                    },
                    decoration: _inputDecoration('اختر المعلم', Icons.person),
                    hint: const Text('اختر معلماً'),
                  ),
                  const SizedBox(height: 15),

                  // Subject Dropdown
                  DropdownButtonFormField<String>(
                    value: _selectedSubject,
                    items: _subjects
                        .map<DropdownMenuItem<String>>(
                          (subject) => DropdownMenuItem<String>(
                        value: subject['id'].toString(),
                        child: Text(subject['name']),
                      ),
                    )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedSubject = value;
                        _selectedSubjectName = _subjects.firstWhere(
                                (s) => s['id'].toString() == value
                        )['name'];
                      });
                    },
                    decoration: _inputDecoration('اختر المادة', Icons.book),
                    hint: const Text('اختر مادة'),
                  ),
                  const SizedBox(height: 25),

                  // Assign Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _assignHeadTeacher,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo.shade700,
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
                        'تعيين',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // معلومات إضافية
          Card(
            color: Colors.indigo.shade50,
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'صلاحيات رئيس المادة:',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildPermissionItem('مراقبة أداء معلمي المادة'),
                  _buildPermissionItem('مراجعة الدرجات والتقييمات'),
                  _buildPermissionItem('تقديم تقارير عن المادة'),
                  _buildPermissionItem('تنسيق المناهج الدراسية'),
                  _buildPermissionItem('تقييم معلمي المادة'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeadTeachersListTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_headTeachers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 80,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'لا يوجد رؤساء مواد',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                _tabController.animateTo(0);
              },
              icon: const Icon(Icons.add),
              label: const Text('تعيين رئيس مادة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo.shade700,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _headTeachers.length,
      itemBuilder: (context, index) {
        final head = _headTeachers[index];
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
                  Colors.indigo.shade50,
                  Colors.white,
                ],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.indigo.shade100,
                child: Text(
                  (head['name']?[0] ?? '?').toUpperCase(),
                  style: TextStyle(
                    color: Colors.indigo.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                head['name'] ?? '',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('المادة: ${head['subject_name'] ?? ''}'),
                  if (head['assigned_date'] != null)
                    Text(
                      'تاريخ التعيين: ${head['assigned_date'].toString().split(' ')[0]}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => _removeHeadTeacher(
                  head['id'],
                  _subjects.firstWhere(
                          (s) => s['name'] == head['subject_name']
                  )['id'],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPermissionItem(String permission) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: Colors.indigo.shade700, size: 18),
          const SizedBox(width: 8),
          Text(permission),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Colors.indigo.shade700),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.indigo.shade700, width: 2),
      ),
    );
  }
}