import 'package:material_ui/material_ui.dart';
import 'biometrics.dart';
import 'token_vault.dart';

enum AppLockState { locked, unlocking, unlocked, signedOut }

const lockAfter = Duration(minutes: 5);
const maxFailures = 5;
const noBiometricsMessage = 'Ative a impressão digital ou o rosto no telemóvel para usar a aplicação.';
const sessionEndedMessage = 'A sua sessão terminou. Entre de novo.';
const tooManyFailuresMessage = 'Demasiadas tentativas. Entre com o email e a palavra-passe.';

/// Starts locked on every cold start, so an app killed during the prompt reopens locked.
class LockController extends ChangeNotifier {
  LockController(this._vault, this._biometrics);

  final TokenVault _vault;
  final Biometrics _biometrics;
  AppLockState _state = AppLockState.locked;
  String? _message;
  int _failures = 0;
  bool _tokenRead = false;

  AppLockState get state => _state;
  String? get message => _message;

  /// Returns the refresh token on the first unlock of this process, so the session can be restored.
  Future<String?> unlock() async {
    if (_state == AppLockState.unlocking || _state == AppLockState.signedOut) return null;
    if (await _biometrics.strength() == BiometricStrength.none) {
      await _signOut(noBiometricsMessage);
      return null;
    }
    _set(AppLockState.unlocking);
    String? token;
    bool ok;
    if (!_tokenRead && _vault.strength == BiometricStrength.strong) {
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
