import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/models/app_user.dart';
import '../../domain/auth_repository.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  /// Starts from the repository's current (restored) session so the router
  /// does not flash the login page for a signed-in operator.
  AuthBloc(this._repository)
      : super(_repository.session == null
            ? const AuthState.unauthenticated()
            : AuthState.authenticated(_repository.session!.user)) {
    on<AuthSessionRestoreRequested>(_onRestore);
    on<AuthLoginRequested>(_onLogin);
    on<AuthLogoutRequested>(_onLogout);
  }

  final AuthRepository _repository;

  Future<void> _onRestore(
    AuthSessionRestoreRequested event,
    Emitter<AuthState> emit,
  ) async {
    final session = await _repository.restore();
    emit(session == null
        ? const AuthState.unauthenticated()
        : AuthState.authenticated(session.user));
  }

  Future<void> _onLogin(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState(status: AuthStatus.authenticating));
    try {
      final session = await _repository.login(
        email: event.email,
        password: event.password,
      );
      emit(AuthState.authenticated(session.user));
    } on AuthException catch (e) {
      emit(AuthState(status: AuthStatus.unauthenticated, error: e.message));
    } on Object {
      emit(const AuthState(
        status: AuthStatus.unauthenticated,
        error: 'Sign-in failed. Please try again.',
      ));
    }
  }

  Future<void> _onLogout(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _repository.logout();
    emit(const AuthState.unauthenticated());
  }
}
