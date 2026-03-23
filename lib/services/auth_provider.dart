// lib/services/auth_provider.dart
import 'package:flutter/material.dart';
import 'sql_server_service.dart';

class AuthProvider extends ChangeNotifier {
  final SqlServerService _dbService = SqlServerService();

  Map<String, dynamic>? _currentUser;
  String? _userRole; // 'admin', 'teacher', 'student'
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? get currentUser => _currentUser;
  String? get userRole => _userRole;
  bool get isLoggedIn => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<bool> loginAdmin(String username, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Ensure database connection
      if (!_dbService.isConnected) {
        final connected = await _dbService.connect();
        if (!connected) {
          _error = 'Failed to connect to database server';
          _isLoading = false;
          notifyListeners();
          return false;
        }
      }

      final admin = await _dbService.getAdmin(username, password);
      if (admin != null) {
        _currentUser = admin;
        _userRole = 'admin';
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = 'Invalid username or password';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      print('Error logging in admin: $e');
      _error = 'Connection error: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> loginTeacher(String username, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Ensure database connection
      if (!_dbService.isConnected) {
        final connected = await _dbService.connect();
        if (!connected) {
          _error = 'Failed to connect to database server';
          _isLoading = false;
          notifyListeners();
          return false;
        }
      }

      final teacher = await _dbService.getTeacher(username, password);
      if (teacher != null) {
        _currentUser = teacher;
        _userRole = 'teacher';
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = 'Invalid username or password';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      print('Error logging in teacher: $e');
      _error = 'Connection error: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> loginStudent(String username, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Ensure database connection
      if (!_dbService.isConnected) {
        final connected = await _dbService.connect();
        if (!connected) {
          _error = 'Failed to connect to database server';
          _isLoading = false;
          notifyListeners();
          return false;
        }
      }

      final student = await _dbService.getStudent(username, password);
      if (student != null) {
        _currentUser = student;
        _userRole = 'student';
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = 'Invalid username or password';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      print('Error logging in student: $e');
      _error = 'Connection error: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void logout() {
    _currentUser = null;
    _userRole = null;
    _error = null;
    notifyListeners();
  }

  // Optional: Method to test connection
  Future<bool> testConnection() async {
    try {
      return await _dbService.connect();
    } catch (e) {
      print('Connection test failed: $e');
      return false;
    }
  }
}