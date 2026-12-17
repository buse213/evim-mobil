import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
}

class User {
  User({required this.name, required this.email});

  factory User.fromJson(Map<String, dynamic> json) =>
      User(name: json['name'] as String, email: json['email'] as String);

  final String name;
  final String email;
}

class Api {
  static const _baseUrl = 'http://127.0.0.1:8080';

  String? _token;

  Future<User> register(String name, String email, String password) =>
      _auth('/auth/register', {
        'name': name,
        'email': email,
        'password': password,
      });

  Future<User> login(String email, String password) =>
      _auth('/auth/login', {'email': email, 'password': password});

  void logout() => _token = null;

  Future<User> _auth(String path, Map<String, String> body) async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl$path'),
          headers: {'Content-Type': 'application/json', ..._authHeader},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw ApiException(data['error'] as String? ?? 'bilinmeyen hata');
    }

    _token = data['token'] as String;
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  Map<String, String> get _authHeader =>
      _token == null ? {} : {'Authorization': 'Bearer $_token'};
}

final api = Api();