// screens/admin_screens/admin_social_worker_dashboard.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/sql_server_service.dart';
import '../../services/auth_provider.dart';

class AdminSocialWorkerDashboard extends StatefulWidget {
  const AdminSocialWorkerDashboard({Key? key}) : super(key: key);

  @override
  State<AdminSocialWorkerDashboard> createState() =>
      _AdminSocialWorkerDashboardState();
}

class _AdminSocialWorkerDashboardState
    extends State<AdminSocialWorkerDashboard> with SingleTickerProviderStateMixin {
  final SqlServerService _dbService = SqlServerService();

  // Controllers for form
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _specializationController = TextEditingController();

  // State variables
  List<Map<String, dynamic>> _socialWorkers = [];
  bool _isLoading = false;
  bool _isConnecting = false;
  String? _errorMessage;
  String? _successMessage;

  // Tab controller
  late TabController _tabController;

  // Selected worker for editing
  Map<String, dynamic>? _selectedWorker;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadSocialWorkers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _qualificationController.dispose();
    _specializationController.dispose();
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

  Future<void> _loadSocialWorkers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _ensureConnection();

      // جلب الأخصائيين الاجتماعيين من قاعدة البيانات
      // هذا يتطلب إنشاء جدول social_workers في قاعدة البيانات
      final result = await _dbService.executeQuery('''
        SELECT * FROM social_workers ORDER BY name
      ''');

      setState(() {
        _socialWorkers = result;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في تحميل البيانات: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _addSocialWorker() async {
    // Validate form
    if (_nameController.text.isEmpty ||
        _usernameController.text.isEmpty ||
        _passwordController.text.isEmpty) {
      _showMessage('يرجى ملء جميع الحقول المطلوبة', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      await _ensureConnection();

      // Check if username already exists
      final checkResult = await _dbService.executeQuery('''
        SELECT id FROM social_workers WHERE username = '${_usernameController.text}'
      ''');

      if (checkResult.isNotEmpty) {
        setState(() {
          _errorMessage = 'اسم المستخدم موجود بالفعل';
          _isLoading = false;
        });
        return;
      }

      // Insert new social worker
      await _dbService.executeNonQuery('''
        INSERT INTO social_workers (
          name, username, password, email, phone, 
          qualification, specialization, created_by, created_at
        ) VALUES (
          '${_nameController.text}',
          '${_usernameController.text}',
          '${_passwordController.text}',
          '${_emailController.text}',
          '${_phoneController.text}',
          '${_qualificationController.text}',
          '${_specializationController.text}',
          ${Provider.of<AuthProvider>(context, listen: false).currentUser?['id'] ?? 0},
          GETDATE()
        )
      ''');

      _clearForm();
      await _loadSocialWorkers();

      setState(() {
        _successMessage = 'تم إضافة الأخصائي بنجاح';
      });

      // Switch to view tab
      _tabController.animateTo(1);

    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في إضافة الأخصائي: $e';
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateSocialWorker() async {
    if (_selectedWorker == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      await _ensureConnection();

      await _dbService.executeNonQuery('''
        UPDATE social_workers SET
          name = '${_nameController.text}',
          username = '${_usernameController.text}',
          email = '${_emailController.text}',
          phone = '${_phoneController.text}',
          qualification = '${_qualificationController.text}',
          specialization = '${_specializationController.text}',
          updated_at = GETDATE()
        WHERE id = ${_selectedWorker!['id']}
      ''');

      setState(() {
        _successMessage = 'تم تحديث بيانات الأخصائي بنجاح';
        _isEditing = false;
        _selectedWorker = null;
      });

      _clearForm();
      await _loadSocialWorkers();

    } catch (e) {
      setState(() {
        _errorMessage = 'خطأ في تحديث البيانات: $e';
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteSocialWorker(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل أنت متأكد من حذف هذا الأخصائي؟'),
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
        DELETE FROM social_workers WHERE id = $id
      ''');

      await _loadSocialWorkers();

      if (mounted) {
        _showMessage('تم حذف الأخصائي بنجاح', isError: false);
      }
    } catch (e) {
      _showMessage('خطأ في حذف الأخصائي: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _editSocialWorker(Map<String, dynamic> worker) {
    setState(() {
      _selectedWorker = worker;
      _isEditing = true;

      _nameController.text = worker['name'] ?? '';
      _usernameController.text = worker['username'] ?? '';
      _passwordController.clear(); // Don't show password
      _emailController.text = worker['email'] ?? '';
      _phoneController.text = worker['phone'] ?? '';
      _qualificationController.text = worker['qualification'] ?? '';
      _specializationController.text = worker['specialization'] ?? '';
    });

    // Switch to add tab
    _tabController.animateTo(0);
  }

  void _clearForm() {
    _nameController.clear();
    _usernameController.clear();
    _passwordController.clear();
    _emailController.clear();
    _phoneController.clear();
    _qualificationController.clear();
    _specializationController.clear();

    setState(() {
      _isEditing = false;
      _selectedWorker = null;
    });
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
          title: const Text('إدارة الأخصائيين الاجتماعيين'),
          backgroundColor: Colors.purple.shade700,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(icon: Icon(Icons.add), text: 'إضافة'),
              Tab(icon: Icon(Icons.list), text: 'عرض الكل'),
              Tab(icon: Icon(Icons.assignment), text: 'المسؤوليات'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadSocialWorkers,
              tooltip: 'تحديث',
            ),
          ],
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildAddWorkerTab(),
            _buildWorkersListTab(),
            _buildResponsibilitiesTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAddWorkerTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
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
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isEditing ? Icons.edit : Icons.person_add,
                        color: Colors.purple.shade700,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _isEditing ? 'تعديل بيانات الأخصائي' : 'إضافة أخصائي اجتماعي جديد',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.purple.shade700,
                        ),
                        textDirection: TextDirection.rtl,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  _buildTextField(
                    controller: _nameController,
                    label: 'الاسم الكامل',
                    icon: Icons.person,
                    required: true,
                  ),

                  const SizedBox(height: 15),

                  _buildTextField(
                    controller: _usernameController,
                    label: 'اسم المستخدم',
                    icon: Icons.account_circle,
                    required: true,
                  ),

                  const SizedBox(height: 15),

                  _buildTextField(
                    controller: _passwordController,
                    label: _isEditing ? 'كلمة المرور (اتركها فارغة لعدم التغيير)' : 'كلمة المرور',
                    icon: Icons.lock,
                    obscureText: true,
                    required: !_isEditing,
                  ),

                  const SizedBox(height: 15),

                  _buildTextField(
                    controller: _emailController,
                    label: 'البريد الإلكتروني',
                    icon: Icons.email,
                    keyboardType: TextInputType.emailAddress,
                  ),

                  const SizedBox(height: 15),

                  _buildTextField(
                    controller: _phoneController,
                    label: 'رقم الهاتف',
                    icon: Icons.phone,
                    keyboardType: TextInputType.phone,
                  ),

                  const SizedBox(height: 15),

                  _buildTextField(
                    controller: _qualificationController,
                    label: 'المؤهل العلمي',
                    icon: Icons.school,
                  ),

                  const SizedBox(height: 15),

                  _buildTextField(
                    controller: _specializationController,
                    label: 'التخصص',
                    icon: Icons.work,
                  ),

                  const SizedBox(height: 25),

                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : (_isEditing ? _updateSocialWorker : _addSocialWorker),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            backgroundColor: Colors.purple.shade700,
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
                              : Text(
                            _isEditing ? 'تحديث البيانات' : 'إضافة',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      if (_isEditing) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _clearForm,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              side: BorderSide(color: Colors.grey.shade400),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('إلغاء'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        prefixIcon: Icon(icon, color: Colors.purple.shade700),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        filled: true,
        fillColor: Colors.grey.shade50,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.purple.shade700, width: 2),
        ),
      ),
      textDirection: TextDirection.rtl,
      enabled: !_isLoading,
    );
  }

  Widget _buildWorkersListTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_socialWorkers.isEmpty) {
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
              'لا يوجد أخصائيون اجتماعيون',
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
              label: const Text('إضافة أخصائي'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purple.shade700,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _socialWorkers.length,
      itemBuilder: (context, index) {
        final worker = _socialWorkers[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: Colors.purple.shade100,
              child: Text(
                (worker['name']?[0] ?? '?').toUpperCase(),
                style: TextStyle(
                  color: Colors.purple.shade700,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: Text(
              worker['name'] ?? '',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(worker['username'] ?? ''),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildInfoRow(Icons.email, 'البريد', worker['email'] ?? 'غير محدد'),
                    _buildInfoRow(Icons.phone, 'الهاتف', worker['phone'] ?? 'غير محدد'),
                    _buildInfoRow(Icons.school, 'المؤهل', worker['qualification'] ?? 'غير محدد'),
                    _buildInfoRow(Icons.work, 'التخصص', worker['specialization'] ?? 'غير محدد'),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        TextButton.icon(
                          onPressed: () => _editSocialWorker(worker),
                          icon: const Icon(Icons.edit, size: 18),
                          label: const Text('تعديل'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.blue,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _deleteSocialWorker(worker['id']),
                          icon: const Icon(Icons.delete, size: 18),
                          label: const Text('حذف'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: Colors.grey.shade700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponsibilitiesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Text(
            'مسؤوليات الأخصائي الاجتماعي',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
            textDirection: TextDirection.rtl,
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
                  _buildResponsibilityItem(
                    'متابعة الطلاب الذين يعانون من مشاكل',
                    Icons.psychology,
                    Colors.purple,
                  ),
                  _buildResponsibilityItem(
                    'تقديم الدعم النفسي والاجتماعي',
                    Icons.support_agent,
                    Colors.blue,
                  ),
                  _buildResponsibilityItem(
                    'التواصل مع أولياء الأمور',
                    Icons.people,
                    Colors.green,
                  ),
                  _buildResponsibilityItem(
                    'تنظيم برامج توعية وإرشاد',
                    Icons.event,
                    Colors.orange,
                  ),
                  _buildResponsibilityItem(
                    'معالجة المشاكل السلوكية',
                    Icons.health_and_safety,
                    Colors.red,
                  ),
                  _buildResponsibilityItem(
                    'تقديم تقارير عن حالة الطلاب',
                    Icons.description,
                    Colors.brown,
                  ),
                  _buildResponsibilityItem(
                    'المساهمة في البرامج الاجتماعية',
                    Icons.diversity_3,
                    Colors.teal,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            color: Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text(
                    'إحصائيات',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('عدد الأخصائيين', _socialWorkers.length.toString(), Icons.people, Colors.purple),
                      _buildStatItem('الحالات النشطة', '0', Icons.cases, Colors.blue),
                      _buildStatItem('التقارير', '0', Icons.assignment, Colors.green),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponsibilityItem(String text, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 15),
              textDirection: TextDirection.rtl,
            ),
          ),
          Icon(Icons.check_circle, color: Colors.green.shade300, size: 16),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 30),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }
}