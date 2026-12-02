import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import 'api_config.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  static const String _tokenKey = 'nirbhay_jwt_token';
  static const String _userKey = 'nirbhay_user_data';

  UserModel? _cachedUser;
  final ValueNotifier<UserModel?> currentUserNotifier = ValueNotifier<UserModel?>(null);
  String? _cachedToken;

  /// Register a new user
  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/auth/register');
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'fullName': fullName,
              'email': email,
              'password': password,
              'phone': phone,
            }),
          )
          .timeout(const Duration(seconds: 45));

      final data = jsonDecode(response.body);

      if (response.statusCode == 201) {
        final token = data['token'];
        final userJson = data['user'];
        final user = UserModel.fromJson(userJson);

        await _saveSession(token, user);
        return {'success': true, 'user': user, 'message': data['message']};
      } else {
        String errorMsg =
            data['message'] ?? 'Registration failed. Please try again.';
        if (data['errors'] is List && (data['errors'] as List).isNotEmpty) {
          errorMsg = (data['errors'] as List).join('\n');
        }
        return {'success': false, 'message': errorMsg};
      }
    } on TimeoutException {
      return {
        'success': false,
        'message':
            'The server is taking too long to respond. It may be starting up — please wait a moment and try again.',
      };
    } catch (e) {
      return {
        'success': false,
        'message':
            'Connection error: Unable to reach backend server (${e.runtimeType}).',
      };
    }
  }

  /// Sign in an existing user
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/auth/login');
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 45));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final token = data['token'];
        final userJson = data['user'];
        final user = UserModel.fromJson(userJson);

        await _saveSession(token, user);
        return {'success': true, 'user': user, 'message': data['message']};
      } else {
        String errorMsg = data['message'] ?? 'Invalid login credentials.';
        if (data['errors'] is List && (data['errors'] as List).isNotEmpty) {
          errorMsg = (data['errors'] as List).join('\n');
        }
        return {'success': false, 'message': errorMsg};
      }
    } on TimeoutException {
      return {
        'success': false,
        'message':
            'The server is taking too long to respond. It may be starting up — please wait a moment and try again.',
      };
    } catch (e) {
      return {
        'success': false,
        'message':
            'Connection error: Unable to reach backend server (${e.runtimeType}).',
      };
    }
  }

  /// Fetch user profile from backend using saved JWT token
  Future<UserModel?> getProfile() async {
    final token = await getToken();
    if (token == null) return null;

    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/users/me');
      final response = await http
          .get(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final user = UserModel.fromJson(data['user']);
        await _updateCachedUser(user);
        return user;
      } else {
        // Token expired or invalid
        await logout();
        return null;
      }
    } catch (e) {
      // Return cached user if offline (includes timeout)
      return _cachedUser ?? await _loadUserFromStorage();
    }
  }

  /// Update user profile
  Future<Map<String, dynamic>> updateProfile({
    String? fullName,
    String? email,
    String? phone,
    String? preferredLanguage,
  }) async {
    final token = await getToken();
    if (token == null) {
      return {'success': false, 'message': 'Not authenticated. Please log in.'};
    }

    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/users/me');
      final Map<String, dynamic> bodyMap = {};
      if (fullName != null) bodyMap['fullName'] = fullName;
      if (email != null) bodyMap['email'] = email;
      if (phone != null) bodyMap['phone'] = phone;
      if (preferredLanguage != null) {
        bodyMap['preferredLanguage'] = preferredLanguage;
        bodyMap['preferred_language'] = preferredLanguage;
      }

      final response = await http.put(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(bodyMap),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final updatedUser = UserModel.fromJson(data['user']);
        await _updateCachedUser(updatedUser);
        return {
          'success': true,
          'user': updatedUser,
          'message': data['message'],
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to update profile.',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection error while updating profile.',
      };
    }
  }

  /// Check if user has an active session
  Future<bool> isLoggedIn() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    final user = await getProfile();
    return user != null;
  }

  /// Get active saved JWT token
  Future<String?> getToken() async {
    if (_cachedToken != null) return _cachedToken;
    try {
      _cachedToken = await _storage.read(key: _tokenKey);
    } catch (e) {
      _cachedToken = null;
    }
    return _cachedToken;
  }

  /// Get currently cached user
  Future<UserModel?> getCurrentUser() async {
    if (_cachedUser != null) return _cachedUser;
    return await _loadUserFromStorage();
  }

  /// Logout user and remove stored session
  Future<void> logout() async {
    _cachedToken = null;
    _cachedUser = null;
    currentUserNotifier.value = null;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (e) {
      // Storage delete error fallback
    }
  }

  /// Permanently delete user account and clear all locally stored sensitive data
  Future<Map<String, dynamic>> deleteAccount() async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Not authenticated.'};
      }
      final url = Uri.parse('${ApiConfig.baseUrl}/users/me');
      final response = await http
          .delete(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200) {
        _cachedToken = null;
        _cachedUser = null;
    currentUserNotifier.value = null;
        await _storage.deleteAll();
        return {'success': true, 'message': data['message'] ?? 'Account deleted.'};
      }
      return {'success': false, 'message': data['message'] ?? 'Failed to delete account.'};
    } catch (e) {
      return {'success': false, 'message': 'Connection error: ${e.runtimeType}'};
    }
  }

  // --- Private Helpers ---

  Future<void> _saveSession(String token, UserModel user) async {
    _cachedToken = token;
    _cachedUser = user;
    currentUserNotifier.value = user;
    try {
      await _storage.write(key: _tokenKey, value: token);
      await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
    } catch (e) {
      // Fallback in memory
    }
  }

  Future<void> _updateCachedUser(UserModel user) async {
    _cachedUser = user;
    currentUserNotifier.value = user;
    try {
      await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
    } catch (e) {
      // Storage write fallback
    }
  }

  Future<UserModel?> _loadUserFromStorage() async {
    try {
      final userStr = await _storage.read(key: _userKey);
      if (userStr != null) {
        final Map<String, dynamic> jsonMap = jsonDecode(userStr);
        _cachedUser = UserModel.fromJson(jsonMap);
        currentUserNotifier.value = _cachedUser;
        return _cachedUser;
      }
    } catch (e) {
      _cachedUser = null;
    currentUserNotifier.value = null;
    }
    return null;
  }
}
