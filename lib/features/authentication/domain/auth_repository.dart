import '../../../shared/models/app_user.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AuthSession {
  const AuthSession({required this.user, required this.accessToken});

  final AppUser user;
  final String accessToken;
}

abstract class AuthRepository {
  AuthSession? get session;

  /// Restores a persisted session, if any.
  Future<AuthSession?> restore();

  /// Throws [AuthException] on invalid credentials.
  Future<AuthSession> login({required String email, required String password});

  Future<void> logout();
}
