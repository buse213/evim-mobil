import 'dart:convert';
import 'dart:typed_data';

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
  Member({
    required this.id,
    required this.name,
    required this.role,
    required this.isMe,
  });

  factory Member.fromJson(Map<String, dynamic> json) => Member(
    id: json['id'] as String,
    name: json['name'] as String,
    role: json['role'] as String,
    isMe: json['is_me'] as bool,
  );

  final String id;
  final String name;
  final String role;
  final bool isMe;
}

class Item {
  Item({
    required this.id,
    required this.name,
    required this.done,
    required this.addedBy,
  });

  factory Item.fromJson(Map<String, dynamic> json) => Item(
    id: json['id'] as String,
    name: json['name'] as String,
    done: json['done'] as bool,
    addedBy: json['added_by'] as String,
  );

  final String id;
  final String name;
  final bool done;
  final String addedBy;
}

String roleText(String role) => role == 'owner' ? 'Ev sahibi' : 'Üye';

class Api {
  static const _baseUrl = 'http://127.0.0.1:8080';
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'token';

  String? _token;

  // Uygulama açılırken kayıtlı oturum varsa kullanıcıyı getirir.
  // Sunucuya ulaşılamazsa hata fırlatır, oturum silinmez.
  Future<User?> restore() async {
    _token = await _storage.read(key: _tokenKey);
    if (_token == null) return null;
    try {
      final data = await send('GET', '/me') as Map<String, dynamic>;
      return User.fromJson(data);
    } on ApiException catch (e) {
      if (e.status != 401) rethrow;
      await _forget(); // Oturumun süresi dolmuş.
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

  // Oturumu hem telefondan hem sunucudan siler.
  Future<void> logout() async {
    // Anahtar önce alınır: hemen yeni giriş yapılırsa o oturum silinmesin.
    final token = _token;
    await _forget();
    if (token == null) return;
    try {
      await http
          .post(
            Uri.parse('$_baseUrl/auth/logout'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Sunucu kapalıysa oturum 30 gün sonra kendiliğinden silinir.
    }
  }

  Future<void> _forget() async {
    _token = null;
    await _storage.delete(key: _tokenKey);
  }

  Future<User> me() async =>
      User.fromJson(await send('GET', '/me') as Map<String, dynamic>);

  Future<User> updateName(String name) async => User.fromJson(
    await send('PATCH', '/me', {'name': name}) as Map<String, dynamic>,
  );

  // Diğer telefonlardaki oturumlar kapanır, bu telefon açık kalır.
  Future<void> changePassword(String current, String newPassword) =>
      send('POST', '/me/password', {'current': current, 'new': newPassword});

  // Hesabı siler ve bu telefondaki oturumu da kapatır.
  Future<void> deleteAccount(String password) async {
    await send('POST', '/me/delete', {'password': password});
    await _forget();
  }

  Future<List<Home>> homes() async {
    final data = await send('GET', '/homes') as List<dynamic>;
    return [for (final h in data) Home.fromJson(h as Map<String, dynamic>)];
  }

  Future<void> createHome(String name) =>
      send('POST', '/homes', {'name': name});

  Future<void> joinHome(String code) =>
      send('POST', '/homes/join', {'invite_code': code});

  Future<List<Member>> members(String homeId) async {
    final data = await send('GET', '/homes/$homeId/members') as List<dynamic>;
    return [for (final m in data) Member.fromJson(m as Map<String, dynamic>)];
  }

  // Evden ayrılır. Son kişi ayrılırsa ev silinir.
  Future<void> leaveHome(String homeId) =>
      send('POST', '/homes/$homeId/leave');

  // Sadece ev sahibi kullanabilir.
  Future<void> removeMember(String homeId, String userId) =>
      send('DELETE', '/homes/$homeId/members/$userId');

  // Yeni davet kodu üretir, eskisi çalışmaz olur.
  Future<String> renewInviteCode(String homeId) async {
    final data =
        await send('POST', '/homes/$homeId/invite-code')
            as Map<String, dynamic>;
    return data['invite_code'] as String;
  }

  Future<List<Item>> items(String homeId) async {
    final data = await send('GET', '/homes/$homeId/items') as List<dynamic>;
    return [for (final i in data) Item.fromJson(i as Map<String, dynamic>)];
  }

  Future<void> addItem(String homeId, String name) =>
      send('POST', '/homes/$homeId/items', {'name': name});

  Future<void> setItemDone(String homeId, String itemId, bool done) =>
      send('PATCH', '/homes/$homeId/items/$itemId', {'done': done});

  Future<void> renameItem(String homeId, String itemId, String name) =>
      send('PATCH', '/homes/$homeId/items/$itemId', {'name': name});

  // Alınanları masraf eklemeden listeden kaldırır.
  Future<void> clearDoneItems(String homeId) =>
      send('POST', '/homes/$homeId/items/clear-done');

  Future<void> deleteItem(String homeId, String itemId) =>
      send('DELETE', '/homes/$homeId/items/$itemId');

  Future<User> _auth(String path, Map<String, Object> body) async {
    final data = await send('POST', path, body) as Map<String, dynamic>;
    final token = data['token'] as String;
    _token = token;
    await _storage.write(key: _tokenKey, value: token);
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  // JSON gönderir, JSON alır.
  Future<dynamic> send(
    String method,
    String path, [
    Map<String, Object>? body,
  ]) async {
    final response = await _request(
      method,
      path,
      type: 'application/json',
      bytes: body == null ? null : utf8.encode(jsonEncode(body)),
    );
    return jsonDecode(response.body);
  }

  // Dosya gönderir (fotoğraf gibi).
  Future<void> upload(String path, Uint8List bytes) =>
      _request('PUT', path, type: 'application/octet-stream', bytes: bytes);

  // Dosya indirir.
  Future<Uint8List> download(String path) async =>
      (await _request('GET', path)).bodyBytes;

  // Bütün istekler buradan geçer.
  Future<http.Response> _request(
    String method,
    String path, {
    String? type,
    List<int>? bytes,
  }) async {
    final request = http.Request(method, Uri.parse('$_baseUrl$path'));
    if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
    if (bytes != null) {
      if (type != null) request.headers['Content-Type'] = type;
      request.bodyBytes = bytes;
    }

    final response = await request
        .send()
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 20));

    if (response.statusCode >= 400) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw ApiException(response.statusCode, data['error'] as String);
    }
    return response;
  }
}

final api = Api();