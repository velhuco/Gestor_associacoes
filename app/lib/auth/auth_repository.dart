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

/// A new Authenticator entry, to add to the coach's authenticator app.
class TotpEnrolment {
  const TotpEnrolment({required this.factorId, required this.secret, required this.uri});
  final String factorId;
  final String secret;

  /// otpauth:// link: opens the authenticator app on the same phone.
  final String uri;
}

/// Whether the club's backend answers right now: the app's internet check.
abstract class BackendProbe {
  Future<bool> reachable();
}

class HttpBackendProbe implements BackendProbe {
  HttpBackendProbe(this._url, this._key, {this.timeout = const Duration(seconds: 3)});
  final String _url, _key;
  final Duration timeout;

  @override
  Future<bool> reachable() async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client.getUrl(Uri.parse('$_url/auth/v1/health')).timeout(timeout);
      req.headers.set('apikey', _key);
      final res = await req.close().timeout(timeout);
      await res.drain<void>();
      return res.statusCode < 500;
    } on Exception {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}

class AuthRepository implements DeviceReporter {
  AuthRepository(this._sb);

  final SupabaseClient _sb;

  String? get refreshToken => _sb.auth.currentSession?.refreshToken;

  /// New refresh tokens as Supabase rotates them, to keep the vault current.
  /// A verified Authenticator code also issues a new one.
  Stream<String> get tokenChanges => _sb.auth.onAuthStateChange
      .where((e) =>
          (e.event == AuthChangeEvent.tokenRefreshed || e.event == AuthChangeEvent.mfaChallengeVerified) &&
          e.session?.refreshToken != null)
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

  /// The coach's Authenticator entry, if they have one (also the one the web panel asks for).
  Future<String?> verifiedTotpFactor() => _guard(() async {
        final f = await _sb.auth.mfa.listFactors();
        return f.totp.isEmpty ? null : f.totp.first.id;
      }, onAuthError: const SessionEnded());

  /// Starts a new Authenticator entry, removing any left from an abandoned one.
  Future<TotpEnrolment> enrolTotp() => _guard(() async {
        for (final f in _sb.auth.currentUser?.factors ?? const <Factor>[]) {
          if (f.factorType == FactorType.totp && f.status != FactorStatus.verified) await _sb.auth.mfa.unenroll(f.id);
        }
        final en = await _sb.auth.mfa.enroll(factorType: FactorType.totp, friendlyName: 'Gestor de Atletas');
        final t = en.totp!;
        return TotpEnrolment(factorId: en.id, secret: t.secret, uri: t.uri);
      }, onAuthError: const SessionEnded());

  /// True when [code] is the current Authenticator code. Throws [Offline] without a network.
  Future<bool> verifyTotp(String factorId, String code) async {
    try {
      await _guard(() => _sb.auth.mfa.challengeAndVerify(factorId: factorId, code: code.replaceAll(' ', '')),
          onAuthError: const WrongCredentials());
      return true;
    } on WrongCredentials {
      return false;
    }
  }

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
