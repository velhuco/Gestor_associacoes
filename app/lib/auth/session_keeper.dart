import 'biometrics.dart';
import 'token_vault.dart';

abstract class DeviceReporter {
  Future<void> reportDevice(String mode, String appVersion);
}

class NoBiometricsException implements Exception {
  const NoBiometricsException();
}

typedef VaultFor = TokenVault Function(BiometricStrength strength);

/// After a password sign-in: pick the vault for this phone's biometrics, keep the token there,
/// and tell the server which mode the phone uses.
class SessionKeeper {
  SessionKeeper(this._biometrics, this._vaultFor, this._reporter, this._appVersion);

  final Biometrics _biometrics;
  final VaultFor _vaultFor;
  final DeviceReporter _reporter;
  final String _appVersion;

  Future<TokenVault> saveAfterSignIn(String refreshToken) async {
    final s = await _biometrics.strength();
    if (s == BiometricStrength.none) throw const NoBiometricsException();
    final vault = _vaultFor(s);
    await vault.store(refreshToken);
    await _reporter.reportDevice(s.name, _appVersion);
    return vault;
  }
}
