import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/mock/mock_fleet.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/models/app_user.dart';
import '../domain/auth_repository.dart';

abstract class AuthDataSource {
  Future<AuthSession> login(String email, String password);
}

/// `POST /auth/login {email, password}` → `{access_token, user: {…}}`.
class AuthRemoteDataSource implements AuthDataSource {
  const AuthRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<AuthSession> login(String email, String password) async {
    try {
      return await guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/login',
          data: {'email': email, 'password': password},
        );
        final body = res.data!;
        return AuthSession(
          user: AppUser.fromJson(body['user'] as Map<String, dynamic>),
          accessToken: body['access_token'] as String,
        );
      });
    } on ApiException catch (e) {
      throw AuthException(
        e.statusCode == 401 ? 'Invalid email or password.' : e.message,
      );
    }
  }
}

/// SIMULATION ONLY — accepts the demo accounts in [MockFleet.users].
class AuthMockDataSource implements AuthDataSource {
  const AuthMockDataSource();

  @override
  Future<AuthSession> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final user = MockFleet.users
        .where((u) => u.email == email.trim().toLowerCase())
        .firstOrNull;
    if (user == null || password != MockFleet.demoPassword) {
      throw const AuthException('Invalid email or password.');
    }
    return AuthSession(user: user, accessToken: 'mock-token-${user.id}');
  }
}

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._dataSource, this._prefs);

  static const _key = 'bh.session';

  final AuthDataSource _dataSource;
  final SharedPreferences _prefs;
  AuthSession? _session;

  @override
  AuthSession? get session => _session;

  @override
  Future<AuthSession?> restore() async {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _session = AuthSession(
        user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
        accessToken: json['access_token'] as String,
      );
    } on Object {
      await _prefs.remove(_key);
    }
    return _session;
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final session = await _dataSource.login(email, password);
    _session = session;
    await _prefs.setString(
      _key,
      jsonEncode({
        'user': session.user.toJson(),
        'access_token': session.accessToken,
      }),
    );
    return session;
  }

  @override
  Future<void> logout() async {
    _session = null;
    await _prefs.remove(_key);
  }
}
