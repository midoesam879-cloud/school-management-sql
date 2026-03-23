import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/auth_provider.dart';
import 'screens/login_screen.dart';
import 'services/sql_server_service.dart'; // Add this import

void main() async {
  // لازم قبل أي حاجة
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ تهيئة SQL Server Express (بدلاً من SQLite)
  final sqlServerService = SqlServerService();
  try {
    await sqlServerService.connect();
    print('✅ Connected to SQL Server Express successfully');
  } catch (e) {
    print('❌ Failed to connect to SQL Server Express: $e');
    // يمكنك إضافة معالجة الخطأ هنا (مثل عرض رسالة للمستخدم)
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
      ],
      child: MaterialApp(
        title: 'نظام إدارة المدرسة',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          useMaterial3: true,
        ),
        home: const LoginScreen(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}