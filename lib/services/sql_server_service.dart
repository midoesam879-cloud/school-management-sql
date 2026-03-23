// lib/services/sql_server_service.dart
class SqlServerService {
  static final SqlServerService _instance = SqlServerService._internal();
  factory SqlServerService() => _instance;
  SqlServerService._internal();

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Future<bool> connect() async {
    _isConnected = true;
    return true;
  }

  Future<void> disconnect() async {
    _isConnected = false;
  }

  // ==================== AUTHENTICATION ====================
  Future<Map<String, dynamic>?> getAdmin(String username, String password) async {
    if (username == 'mohamed esam' && password == '1234') {
      return {'id': 1, 'username': 'mohamed esam', 'fullName': 'Mohamed Esam'};
    }
    return null;
  }

  Future<Map<String, dynamic>?> getTeacher(String username, String password) async {
    if (username == 'teacher' && password == '1234') {
      return {'id': 1, 'name': 'Teacher', 'subject': 'رياضيات', 'username': 'teacher'};
    }
    return null;
  }

  Future<Map<String, dynamic>?> getStudent(String username, String password) async {
    if (username == 'student' && password == '1234') {
      return {'id': 1, 'name': 'Student', 'gradeLevel': 'الصف الأول', 'classId': 1, 'username': 'student'};
    }
    return null;
  }

  // ==================== TEACHER ====================
  Future<List<Map<String, dynamic>>> getAllTeachers() async => [];
  Future<int> addTeacher(String name, String subject, String username, String password) async => 1;

  // ==================== STUDENT ====================
  Future<List<Map<String, dynamic>>> getAllStudents() async => [];
  Future<int> addStudent(String name, String username, String password, String grade, int classId) async => 1;

  // ==================== CLASS ====================
  Future<List<Map<String, dynamic>>> getAllClasses() async => [];
  Future<int> addClass(String name, String gradeLevel, int capacity) async => 1;
  Future<void> deleteClass(int id) async {}

  // ==================== SUBJECT ====================
  Future<List<Map<String, dynamic>>> getAllSubjects() async {
    return [
      {'id': 1, 'name': 'عربي'}, {'id': 2, 'name': 'حساب'},
      {'id': 3, 'name': 'انجليزي'}, {'id': 4, 'name': 'علوم'},
      {'id': 5, 'name': 'دين'}, {'id': 6, 'name': 'دراسات'},
    ];
  }
  Future<int> getSubjectIdByName(String name) async => 1;

  // ==================== CLASS-TEACHER ====================
  Future<void> assignTeacherToClass(int classId, int teacherId, String subject) async {}
  Future<List<Map<String, dynamic>>> getTeacherClasses(int teacherId) async => [];
  Future<List<Map<String, dynamic>>> getClassStudents(int classId) async => [];

  // ==================== GRADES ====================
  Future<void> addGrade(int studentId, int teacherId, int subjectId, double grade) async {}
  Future<List<Map<String, dynamic>>> getStudentGrades(int studentId) async => [];

  // ==================== ATTENDANCE ====================
  Future<void> addAttendance(int studentId, int teacherId, int subjectId, String date, String status) async {}
  Future<bool> hasAttendanceForDay(int studentId, int subjectId, String date) async => false;
  Future<List<Map<String, dynamic>>> getStudentAttendance(int studentId) async => [];

  // ==================== SCHEDULE ====================
  Future<List<Map<String, dynamic>>> getClassSchedule(int classId) async => [];
  Future<void> addSchedule(int classId, int teacherId, int subjectId, String day, int period) async {}

  // ==================== NOTIFICATIONS ====================
  Future<void> addNotification(String title, String content, int createdBy) async {}
  Future<List<Map<String, dynamic>>> getStudentNotifications() async => [];

  // ==================== QUERY ====================
  Future<int> executeNonQuery(String query) async => 0;
  Future<List<Map<String, dynamic>>> executeQuery(String query) async => [];
}