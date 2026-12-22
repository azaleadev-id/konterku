import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';

class AuthRepository {
  AuthRepository({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'auth.bearer_token';
  final FlutterSecureStorage _storage;

  Future<AuthUser> login({
    String username = '',
    String password = '',
    String operatorPin = '',
  }) async {
    final response = await ApiClient.postJson(
      '/api/auth/login',
      requiresAuth: false,
      data: {
        if (operatorPin.trim().isNotEmpty)
          'operator_pin': operatorPin.trim()
        else ...{
          'username': username.trim(),
          'password': password,
        },
        'device_name': 'Konterku Android',
      },
    );
    final data = response['data'];
    if (data is! Map<String, dynamic> || data['token'] is! String) {
      throw const ApiException('Respons login tidak valid.');
    }
    final token = data['token'] as String;
    final userJson = data['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const ApiException('Data akun pada respons login tidak valid.');
    }
    final user = AuthUser.fromJson(userJson);
    ApiClient.setBearerToken(
      token,
      role: user.role,
      userId: user.id,
      ownerId: user.storeOwnerId,
    );
    await _storage.write(key: _tokenKey, value: token);
    return user;
  }

  Future<AuthUser?> restoreSession() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) return null;
    ApiClient.setBearerToken(token);
    try {
      final response = await ApiClient.getJson(
        '/api/auth/me',
        requiresAuth: true,
      );
      final data = response['data'];
      final userJson = data is Map<String, dynamic> ? data['user'] : null;
      if (userJson is! Map<String, dynamic>) {
        throw const ApiException('Respons sesi tidak valid.');
      }
      final user = AuthUser.fromJson(userJson);
      ApiClient.setBearerToken(
        token,
        role: user.role,
        userId: user.id,
        ownerId: user.storeOwnerId,
      );
      return user;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await clearSession();
        return null;
      }
      // Preserve the token on transient network failures; the user can retry.
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await ApiClient.postJson('/api/auth/logout', requiresAuth: true);
    } catch (_) {
      // Local sign-out must still work when the server cannot be reached.
    } finally {
      await clearSession();
    }
  }

  Future<void> clearSession() async {
    ApiClient.setBearerToken(null);
    await _storage.delete(key: _tokenKey);
  }
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    required this.ownerId,
  });

  final String id;
  final String name;
  final String username;
  final String role;
  final String? ownerId;

  bool get canUseStore => role == 'owner' || role == 'employee';
  String? get storeOwnerId => ownerId ?? (role == 'owner' ? id : null);

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    username: json['username']?.toString() ?? '',
    role: json['role']?.toString() ?? '',
    ownerId: json['owner_id']?.toString(),
  );
}
