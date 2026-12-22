import 'package:material_ui/material_ui.dart';
import 'biometrics.dart';
import 'pattern_store.dart';
import 'token_vault.dart';

enum AppLockState { locked, unlocking, unlocked, signedOut }

const lockAfter = Duration(minutes: 5);
const maxFailures = 5;
const biometricsGoneMessage = 'A impressão digital ou o rosto deixou de estar ativo neste telemóvel. Entre de novo.';
const sessionEndedMessage = 'A sua sessão terminou. Entre de novo.';
const tooManyFailuresMessage = 'Demasiadas tentativas. Entre com o email e a palavra-passe.';

/// What checking an Authenticator code gave.
enum CodeOutcome { ok, wrong, offline, sessionEnded }

/// Starts locked on every cold start, so an app killed during the prompt reopens locked.
/// A biometric phone unlocks with [unlock]. A phone without biometrics unlocks with
/// [unlockWithCode] when the backend can be reached, and with [unlockWithPattern] when not.
class LockController extends ChangeNotifier {
  LockController(this._vault, this._biometrics, [this._pattern]);

  final TokenVault _vault;
  final Biometrics _biometrics;
  final PatternStore? _pattern;
  AppLockState _state = AppLockState.locked;
  String? _message;
  int _failures = 0;
  bool _tokenRead = false;

  AppLockState get state => _state;
  String? get message => _message;
  LockMode get mode => _vault.mode;

  /// Wrong patterns left before the app asks for the email and password again.
  Future<int> patternTriesLeft() async => maxFailures - (await _pattern?.failures() ?? 0);

  /// Biometric unlock. Returns the refresh token on the first unlock of this process,
  /// so the session can be restored.
  Future<String?> unlock() async {
    if (_vault.mode == LockMode.pattern) return null; // the lock screen draws the pattern instead
    if (_state == AppLockState.unlocking || _state == AppLockState.signedOut) return null;
    if (await _biometrics.strength() == BiometricStrength.none) {
      await _signOut(biometricsGoneMessage);
      return null;
    }
    _set(AppLockState.unlocking);
    String? token;
    bool ok;
    if (!_tokenRead && _vault.mode == LockMode.strong) {
      token = await _vault.read(); // the Keystore / Keychain prompt is the biometric check
      ok = token != null;
    } else {
      ok = await _biometrics.authenticate();
      if (ok && !_tokenRead) {
        token = await _vault.read();
        if (token == null) {
          await _signOut(sessionEndedMessage);
          return null;
        }
      }
    }
    if (!ok) {
      _failures++;
      if (_failures >= maxFailures) {
        await _signOut(tooManyFailuresMessage);
      } else {
        _set(AppLockState.locked);
      }
      return null;
    }
    return _unlocked(token);
  }

  /// Pattern unlock. The count of wrong patterns is kept on the phone, so closing the app
  /// does not reset it. Returns the refresh token as [unlock] does.
  Future<String?> unlockWithPattern(List<int> dots) async {
    final store = _pattern;
    if (store == null || _vault.mode != LockMode.pattern) return null;
    if (_state == AppLockState.unlocking || _state == AppLockState.signedOut) return null;
    _set(AppLockState.unlocking);
    if (!await store.isSet()) {
      await _signOut(sessionEndedMessage);
      return null;
    }
    if (!await store.matches(dots)) {
      final n = await store.failures() + 1;
      await store.setFailures(n);
      if (n >= maxFailures) {
        await _signOut(tooManyFailuresMessage);
      } else {
        _set(AppLockState.locked);
      }
      return null;
    }
    await store.setFailures(0);
    String? token;
    if (!_tokenRead) {
      token = await _vault.read();
      if (token == null) {
        await _signOut(sessionEndedMessage);
        return null;
      }
    }
    return _unlocked(token);
  }

  /// The refresh token, for the caller to restore the session before it checks a code.
  /// Null on a biometric phone, where reading the vault is itself the check.
  Future<String?> tokenForCode() async => _vault.mode == LockMode.pattern ? _vault.read() : null;

  /// Authenticator code unlock: [check] restores the session if needed and verifies the code.
  /// Wrong codes count with wrong patterns, on the phone. True when the app is now unlocked.
  Future<bool> unlockWithCode(Future<CodeOutcome> Function() check) async {
    final store = _pattern;
    if (store == null || _vault.mode != LockMode.pattern) return false;
    if (_state == AppLockState.unlocking || _state == AppLockState.signedOut) return false;
    _set(AppLockState.unlocking);
    switch (await check()) {
      case CodeOutcome.ok:
        await store.setFailures(0);
        _unlocked(null);
        return true;
      case CodeOutcome.wrong:
        final n = await store.failures() + 1;
        await store.setFailures(n);
        if (n >= maxFailures) {
          await _signOut(tooManyFailuresMessage);
        } else {
          _set(AppLockState.locked);
        }
      case CodeOutcome.offline:
        _set(AppLockState.locked);
      case CodeOutcome.sessionEnded:
        await _signOut(sessionEndedMessage);
    }
    return false;
  }

  String? _unlocked(String? token) {
    _failures = 0;
    _tokenRead = true;
    _message = null;
    _set(AppLockState.unlocked);
    return token;
  }

  void onResume(Duration away) {
    if (_state == AppLockState.unlocked && away >= lockAfter) _set(AppLockState.locked);
  }

  /// The server refused the session (revoked by the admin, or expired).
  Future<void> onAuthFailure() => _signOut(sessionEndedMessage);

  /// After a fresh email + password sign-in the token was just stored: no prompt needed.
  void signedIn() {
    _failures = 0;
    _tokenRead = true;
    _message = null;
    _set(AppLockState.unlocked);
  }

  Future<void> signOut() => _signOut(null);

  Future<void> _signOut(String? message) async {
    await _vault.clear();
    await _pattern?.clear();
    _tokenRead = false;
    _failures = 0;
    _message = message;
    _set(AppLockState.signedOut);
  }

  void _set(AppLockState s) {
    _state = s;
    notifyListeners();
  }
}
