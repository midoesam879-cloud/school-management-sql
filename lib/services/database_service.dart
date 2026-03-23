import 'package:mssql_connection/mssql_connection.dart';

class SqlServerService {
  static final SqlServerService _instance = SqlServerService._internal();
  factory SqlServerService() => _instance;
  SqlServerService._internal();

  MssqlConnection? _connection;
  bool get isConnected => _connection != null;

  // SQL Server Connection Parameters - UPDATE THESE WITH YOUR VALUES
  final String _server = 'localhost';
  final String _port = '1433';
  final String _database = 'SchoolManagement';
  final String _username = 'sa';
  final String _password = '1234'; // غير كلمة المرور

  Future<bool> connect() async {
    try {
      // استخدام صيغة الاتصال الصحيحة
      _connection = await MssqlConnection.connect(
        'Server=$_server,$_port;Database=$_database;User Id=$_username;Password=$_password;',
      );

      print('✅ Connected to SQL Server successfully');

      // إنشاء الجداول إذا لم تكن موجودة
      await _createTablesIfNotExist();
      await _insertDefaultData();

      return true;
    } catch (e) {
      print('❌ Connection error: $e');
      return false;
    }
  }

  Future<void> disconnect() async {
    try {
      await _connection?.close();
    } catch (e) {
      print('Disconnect error: $e');
    }
    _connection = null;
  }

  Future<void> _createTablesIfNotExist() async {
    try {
      // جدول المديرين
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='admins' AND xtype='U')
        CREATE TABLE admins (
          id INT IDENTITY(1,1) PRIMARY KEY,
          username NVARCHAR(255) UNIQUE,
          password NVARCHAR(255),
          fullName NVARCHAR(255)
        )
      ''');

      // جدول المعلمين
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='teachers' AND xtype='U')
        CREATE TABLE teachers (
          id INT IDENTITY(1,1) PRIMARY KEY,
          name NVARCHAR(255),
          subject NVARCHAR(255),
          username NVARCHAR(255) UNIQUE,
          password NVARCHAR(255),
          isHead INT DEFAULT 0
        )
      ''');

      // جدول الفصول
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='classes' AND xtype='U')
        CREATE TABLE classes (
          id INT IDENTITY(1,1) PRIMARY KEY,
          name NVARCHAR(255),
          gradeLevel NVARCHAR(50),
          capacity INT
        )
      ''');

      // جدول الطلاب
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='students' AND xtype='U')
        CREATE TABLE students (
          id INT IDENTITY(1,1) PRIMARY KEY,
          name NVARCHAR(255),
          username NVARCHAR(255) UNIQUE,
          password NVARCHAR(255),
          gradeLevel NVARCHAR(50),
          classId INT,
          FOREIGN KEY (classId) REFERENCES classes(id)
        )
      ''');

      // جدول المواد
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='subjects' AND xtype='U')
        CREATE TABLE subjects (
          id INT IDENTITY(1,1) PRIMARY KEY,
          name NVARCHAR(255) UNIQUE
        )
      ''');

      // جدول ربط المعلمين بالفصول
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='class_teacher' AND xtype='U')
        CREATE TABLE class_teacher (
          id INT IDENTITY(1,1) PRIMARY KEY,
          classId INT,
          teacherId INT,
          subject NVARCHAR(255),
          FOREIGN KEY (classId) REFERENCES classes(id),
          FOREIGN KEY (teacherId) REFERENCES teachers(id)
        )
      ''');

      // جدول الجدول الدراسي
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='schedule' AND xtype='U')
        CREATE TABLE schedule (
          id INT IDENTITY(1,1) PRIMARY KEY,
          classId INT,
          teacherId INT,
          subjectId INT,
          dayOfWeek NVARCHAR(50),
          period INT,
          FOREIGN KEY (classId) REFERENCES classes(id),
          FOREIGN KEY (teacherId) REFERENCES teachers(id),
          FOREIGN KEY (subjectId) REFERENCES subjects(id)
        )
      ''');

      // جدول الدرجات
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='grades' AND xtype='U')
        CREATE TABLE grades (
          id INT IDENTITY(1,1) PRIMARY KEY,
          studentId INT,
          teacherId INT,
          subjectId INT,
          grade FLOAT,
          FOREIGN KEY (studentId) REFERENCES students(id),
          FOREIGN KEY (teacherId) REFERENCES teachers(id),
          FOREIGN KEY (subjectId) REFERENCES subjects(id)
        )
      ''');

      // جدول الحضور
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='attendance' AND xtype='U')
        CREATE TABLE attendance (
          id INT IDENTITY(1,1) PRIMARY KEY,
          studentId INT,
          teacherId INT,
          subjectId INT,
          date DATE,
          status NVARCHAR(50),
          FOREIGN KEY (studentId) REFERENCES students(id),
          FOREIGN KEY (teacherId) REFERENCES teachers(id),
          FOREIGN KEY (subjectId) REFERENCES subjects(id)
        )
      ''');

      // جدول الإشعارات
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='notifications' AND xtype='U')
        CREATE TABLE notifications (
          id INT IDENTITY(1,1) PRIMARY KEY,
          title NVARCHAR(255),
          content NVARCHAR(MAX),
          createdBy INT,
          createdAt DATETIME,
          FOREIGN KEY (createdBy) REFERENCES admins(id)
        )
      ''');

      // جدول رؤساء المواد
      await _execute('''
        IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='head_teachers' AND xtype='U')
        CREATE TABLE head_teachers (
          id INT IDENTITY(1,1) PRIMARY KEY,
          teacher_id INT NOT NULL,
          subject_id INT NOT NULL,
          assigned_date DATETIME DEFAULT GETDATE(),
          FOREIGN KEY (teacher_id) REFERENCES teachers(id),
          FOREIGN KEY (subject_id) REFERENCES subjects(id),
          UNIQUE(teacher_id, subject_id)
        )
      ''');

      print('✅ Tables created successfully');
    } catch (e) {
      print('Error creating tables: $e');
    }
  }

  Future<void> _insertDefaultData() async {
    try {
      // إضافة المواد الافتراضية
      final subjects = ['عربي', 'حساب', 'انجليزي', 'علوم', 'دين', 'دراسات'];
      for (final subject in subjects) {
        await _execute('''
          IF NOT EXISTS (SELECT * FROM subjects WHERE name = '$subject')
          INSERT INTO subjects (name) VALUES ('$subject')
        ''');
      }

      // إضافة المدير الافتراضي
      final adminExists = await _query('''
        SELECT * FROM admins WHERE username = 'mohamed esam'
      ''');

      if (adminExists.isEmpty) {
        await _execute('''
          INSERT INTO admins (username, password, fullName)
          VALUES ('mohamed esam', '1234', 'Mohamed Esam')
        ''');
        print('✅ Default admin created');
      }
    } catch (e) {
      print('Error inserting default data: $e');
    }
  }

  // دالة مساعدة لتنفيذ الاستعلامات
  Future<List<Map<String, dynamic>>> _query(String query) async {
    if (_connection == null) {
      throw Exception('Not connected to database');
    }
    try {
      return await _connection!.execute(query);
    } catch (e) {
      print('Query error: $e');
      rethrow;
    }
  }

  // دالة مساعدة لتنفيذ الأوامر
  Future<int> _execute(String query) async {
    if (_connection == null) {
      throw Exception('Not connected to database');
    }
    try {
      final result = await _connection!.execute(query);
      return result.length;
    } catch (e) {
      print('Execute error: $e');
      rethrow;
    }
  }

  // ==================== PUBLIC METHODS ====================

  Future<Map<String, dynamic>?> getAdmin(String username, String password) async {
    try {
      final result = await _query('''
        SELECT * FROM admins 
        WHERE username = '$username' AND password = '$password'
      ''');
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error in getAdmin: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> getTeacher(String username, String password) async {
    try {
      final result = await _query('''
        SELECT * FROM teachers 
        WHERE username = '$username' AND password = '$password'
      ''');
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error in getTeacher: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> getStudent(String username, String password) async {
    try {
      final result = await _query('''
        SELECT * FROM students 
        WHERE username = '$username' AND password = '$password'
      ''');
      return result.isNotEmpty ? result.first : null;
    } catch (e) {
      print('Error in getStudent: $e');
      return null;
    }
  }

  Future<int> addTeacher(String name, String subject, String username, String password) async {
    try {
      await _execute('''
        INSERT INTO teachers (name, subject, username, password, isHead)
        VALUES ('$name', '$subject', '$username', '$password', 0)
      ''');
      final result = await _query('SELECT SCOPE_IDENTITY() as id');
      return (result.first['id'] as num).toInt();
    } catch (e) {
      print('Error in addTeacher: $e');
      rethrow;
    }
  }

  Future<int> addStudent(String name, String username, String password, String grade, int classId) async {
    try {
      await _execute('''
        INSERT INTO students (name, username, password, gradeLevel, classId)
        VALUES ('$name', '$username', '$password', '$grade', $classId)
      ''');
      final result = await _query('SELECT SCOPE_IDENTITY() as id');
      return (result.first['id'] as num).toInt();
    } catch (e) {
      print('Error in addStudent: $e');
      rethrow;
    }
  }

  Future<int> addClass(String name, String gradeLevel, int capacity) async {
    try {
      await _execute('''
        INSERT INTO classes (name, gradeLevel, capacity)
        VALUES ('$name', '$gradeLevel', $capacity)
      ''');
      final result = await _query('SELECT SCOPE_IDENTITY() as id');
      return (result.first['id'] as num).toInt();
    } catch (e) {
      print('Error in addClass: $e');
      rethrow;
    }
  }

  Future<void> deleteClass(int id) async {
    try {
      await _execute('DELETE FROM classes WHERE id = $id');
    } catch (e) {
      print('Error in deleteClass: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getAllTeachers() async {
    try {
      return await _query('SELECT * FROM teachers');
    } catch (e) {
      print('Error in getAllTeachers: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getAllStudents() async {
    try {
      return await _query('SELECT * FROM students');
    } catch (e) {
      print('Error in getAllStudents: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getAllClasses() async {
    try {
      return await _query('SELECT * FROM classes');
    } catch (e) {
      print('Error in getAllClasses: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getAllSubjects() async {
    try {
      return await _query('SELECT * FROM subjects');
    } catch (e) {
      print('Error in getAllSubjects: $e');
      return [];
    }
  }

  Future<void> assignTeacherToClass(int classId, int teacherId, String subject) async {
    try {
      await _execute('''
        INSERT INTO class_teacher (classId, teacherId, subject)
        VALUES ($classId, $teacherId, '$subject')
      ''');
    } catch (e) {
      print('Error in assignTeacherToClass: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getTeacherClasses(int teacherId) async {
    try {
      return await _query('''
        SELECT c.*
        FROM classes c
        JOIN class_teacher ct ON ct.classId = c.id
        WHERE ct.teacherId = $teacherId
      ''');
    } catch (e) {
      print('Error in getTeacherClasses: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getClassStudents(int classId) async {
    try {
      return await _query('''
        SELECT * FROM students WHERE classId = $classId
      ''');
    } catch (e) {
      print('Error in getClassStudents: $e');
      return [];
    }
  }

  Future<int> getSubjectIdByName(String name) async {
    try {
      final result = await _query('''
        SELECT id FROM subjects WHERE name = '$name'
      ''');
      return result.first['id'] as int;
    } catch (e) {
      print('Error in getSubjectIdByName: $e');
      return 1;
    }
  }

  Future<void> addGrade(int studentId, int teacherId, int subjectId, double grade) async {
    try {
      await _execute('''
        INSERT INTO grades (studentId, teacherId, subjectId, grade)
        VALUES ($studentId, $teacherId, $subjectId, $grade)
      ''');
    } catch (e) {
      print('Error in addGrade: $e');
      rethrow;
    }
  }

  Future<void> addAttendance(int studentId, int teacherId, int subjectId, String date, String status) async {
    try {
      await _execute('''
        INSERT INTO attendance (studentId, teacherId, subjectId, date, status)
        VALUES ($studentId, $teacherId, $subjectId, '$date', '$status')
      ''');
    } catch (e) {
      print('Error in addAttendance: $e');
      rethrow;
    }
  }

  Future<bool> hasAttendanceForDay(int studentId, int subjectId, String date) async {
    try {
      final result = await _query('''
        SELECT * FROM attendance 
        WHERE studentId = $studentId AND subjectId = $subjectId AND date = '$date'
      ''');
      return result.isNotEmpty;
    } catch (e) {
      print('Error in hasAttendanceForDay: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getStudentGrades(int studentId) async {
    try {
      return await _query('''
        SELECT g.grade, s.name AS subject, t.name AS teacher
        FROM grades g
        JOIN subjects s ON g.subjectId = s.id
        JOIN teachers t ON g.teacherId = t.id
        WHERE g.studentId = $studentId
      ''');
    } catch (e) {
      print('Error in getStudentGrades: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getStudentAttendance(int studentId) async {
    try {
      return await _query('''
        SELECT a.date, a.status, s.name AS subject, t.name AS teacher
        FROM attendance a
        JOIN subjects s ON a.subjectId = s.id
        JOIN teachers t ON a.teacherId = t.id
        WHERE a.studentId = $studentId
      ''');
    } catch (e) {
      print('Error in getStudentAttendance: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getClassSchedule(int classId) async {
    try {
      return await _query('''
        SELECT sc.dayOfWeek, sc.period, t.name AS teacher, s.name AS subject
        FROM schedule sc
        JOIN teachers t ON sc.teacherId = t.id
        JOIN subjects s ON sc.subjectId = s.id
        WHERE sc.classId = $classId
      ''');
    } catch (e) {
      print('Error in getClassSchedule: $e');
      return [];
    }
  }

  Future<void> addSchedule(int classId, int teacherId, int subjectId, String day, int period) async {
    try {
      await _execute('''
        INSERT INTO schedule (classId, teacherId, subjectId, dayOfWeek, period)
        VALUES ($classId, $teacherId, $subjectId, '$day', $period)
      ''');
    } catch (e) {
      print('Error in addSchedule: $e');
      rethrow;
    }
  }

  Future<void> addNotification(String title, String content, int createdBy) async {
    try {
      await _execute('''
        INSERT INTO notifications (title, content, createdBy, createdAt)
        VALUES ('$title', '$content', $createdBy, GETDATE())
      ''');
    } catch (e) {
      print('Error in addNotification: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getStudentNotifications() async {
    try {
      return await _query('''
        SELECT * FROM notifications ORDER BY createdAt DESC
      ''');
    } catch (e) {
      print('Error in getStudentNotifications: $e');
      return [];
    }
  }
}