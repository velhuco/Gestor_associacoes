import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'session_keeper.dart';

class SignInResult {
  const SignInResult({required this.refreshToken, required this.mustChangePassword});
  final String refreshToken;
  final bool mustChangePassword;
}

/// Errors the screens turn into pt-PT messages.
sealed class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
}

class WrongCredentials extends AuthFailure {
  const WrongCredentials() : super('Email ou palavra-passe errados');
}

class Offline extends AuthFailure {
  const Offline() : super('Sem rede. Tente de novo quando tiver ligação.');
}

class SessionEnded extends AuthFailure {
  const SessionEnded() : super('A sua sessão terminou. Entre de novo.');
}

class AuthRepository implements DeviceReporter {
  AuthRepository(this._sb);

  final SupabaseClient _sb;

  String? get refreshToken => _sb.auth.currentSession?.refreshToken;

  /// New refresh tokens as Supabase rotates them, to keep the vault current.
  Stream<String> get tokenChanges => _sb.auth.onAuthStateChange
      .where((e) => e.event == AuthChangeEvent.tokenRefreshed && e.session?.refreshToken != null)
      .map((e) => e.session!.refreshToken!);

  /// Fires when the server ends the session (revoked by the admin, or the refresh token is gone).
  Stream<void> get sessionEnded => _sb.auth.onAuthStateChange.where((e) => e.event == AuthChangeEvent.signedOut);

  Future<SignInResult> signIn(String email, String password) => _guard(() async {
        final res = await _sb.auth.signInWithPassword(email: email.trim(), password: password);
        final prof = await _sb.from('profiles').select('must_change_password').eq('id', res.user!.id).single();
        return SignInResult(refreshToken: res.session!.refreshToken!, mustChangePassword: prof['must_change_password'] == true);
      }, onAuthError: const WrongCredentials());

  Future<void> restore(String refreshToken) => _guard(() => _sb.auth.setSession(refreshToken), onAuthError: const SessionEnded());

  Future<void> changePassword(String newPassword) => _guard(() async {
        await _sb.auth.updateUser(UserAttributes(password: newPassword));
        await _sb.rpc('password_changed');
      }, onAuthError: const SessionEnded());

  @override
  Future<void> reportDevice(String mode, String appVersion) =>
      _sb.rpc('report_device', params: {'p_biometric_mode': mode, 'p_app_version': appVersion});

  Future<void> signOut() async {
    try {
      await _sb.auth.signOut();
    } on Exception {
      // Offline: the local session is gone anyway and the vault is cleared by the caller.
    }
  }

  Future<T> _guard<T>(Future<T> Function() f, {required AuthFailure onAuthError}) async {
    try {
      return await f();
    } on AuthRetryableFetchException {
      throw const Offline();
    } on AuthException {
      throw onAuthError;
    } on SocketException {
      throw const Offline();
    } on TimeoutException {
      throw const Offline();
    }
  }
}
