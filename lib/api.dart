import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;
}

String errorText(Object error) =>
    error is ApiException ? error.message : 'Sunucuya ulaşılamadı';

class User {
  User({required this.name, required this.email});

  factory User.fromJson(Map<String, dynamic> json) =>
      User(name: json['name'] as String, email: json['email'] as String);

  final String name;
  final String email;
}

class Home {
  Home({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.role,
  });

  factory Home.fromJson(Map<String, dynamic> json) => Home(
    id: json['id'] as String,
    name: json['name'] as String,
    inviteCode: json['invite_code'] as String,
    role: json['role'] as String,
  );

  final String id;
  final String name;
  final String inviteCode;
  final String role;
}

class Member {
  Member({required this.name, required this.role});

  factory Member.fromJson(Map<String, dynamic> json) =>
      Member(name: json['name'] as String, role: json['role'] as String);

  final String name;
  final String role;
}

String roleText(String role) => role == 'owner' ? 'Ev sahibi' : 'Üye';

class Api {
  static const _baseUrl = 'http://127.0.0.1:8080';
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'token';

  String? _token;

  // Uygulama açılırken kayıtlı oturum varsa kullanıcıyı getirir.
  Future<User?> restore() async {
    _token = await _storage.read(key: _tokenKey);
    if (_token == null) return null;
    try {
      final data = await _send('GET', '/me') as Map<String, dynamic>;
      return User.fromJson(data);
    } on ApiException catch (e) {
      if (e.status != 401) rethrow;
      await logout(); // Oturumun süresi dolmuş.
      return null;
    }
  }

  Future<User> register(String name, String email, String password) =>
      _auth('/auth/register', {
        'name': name,
        'email': email,
        'password': password,
      });

  Future<User> login(String email, String password) =>
      _auth('/auth/login', {'email': email, 'password': password});

  Future<void> logout() async {
    _token = null;
    await _storage.delete(key: _tokenKey);
  }

  Future<List<Home>> homes() async {
    final data = await _send('GET', '/homes') as List<dynamic>;
    return [for (final h in data) Home.fromJson(h as Map<String, dynamic>)];
  }

  Future<void> createHome(String name) =>
      _send('POST', '/homes', {'name': name});

  Future<void> joinHome(String code) =>
      _send('POST', '/homes/join', {'invite_code': code});

  Future<List<Member>> members(String homeId) async {
    final data = await _send('GET', '/homes/$homeId/members') as List<dynamic>;
    return [for (final m in data) Member.fromJson(m as Map<String, dynamic>)];
  }

  Future<User> _auth(String path, Map<String, String> body) async {
    final data = await _send('POST', path, body) as Map<String, dynamic>;
    final token = data['token'] as String;
    _token = token;
    await _storage.write(key: _tokenKey, value: token);
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  // Bütün istekler buradan geçer.
  Future<dynamic> _send(
    String method,
    String path, [
    Map<String, String>? body,
  ]) async {
    final request = http.Request(method, Uri.parse('$_baseUrl$path'));
    if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final response = await request
        .send()
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 10));

    final dynamic data = jsonDecode(response.body);
    if (response.statusCode >= 400) {
      throw ApiException(
        response.statusCode,
        (data as Map<String, dynamic>)['error'] as String,
      );
    }
    return data;
  }
}

final api = Api();