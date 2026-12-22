import 'biometrics.dart';
import 'token_vault.dart';

abstract class DeviceReporter {
  Future<void> reportDevice(String mode, String appVersion);
}

typedef VaultFor = TokenVault Function(LockMode mode);

/// The lock this phone can use: its biometrics when it has any, otherwise the app's own pattern.
Future<LockMode> lockModeFor(Biometrics biometrics) async => switch (await biometrics.strength()) {
      BiometricStrength.strong => LockMode.strong,
      BiometricStrength.weak => LockMode.weak,
      BiometricStrength.none => LockMode.pattern,
    };

/// After a password sign-in: pick the vault for this phone's lock, keep the token there,
/// and tell the server which mode the phone uses.
class SessionKeeper {
  SessionKeeper(this._biometrics, this._vaultFor, this._reporter, this._appVersion);

  final Biometrics _biometrics;
  final VaultFor _vaultFor;
  final DeviceReporter _reporter;
  final String _appVersion;

  Future<TokenVault> saveAfterSignIn(String refreshToken) async {
    final mode = await lockModeFor(_biometrics);
    final vault = _vaultFor(mode);
    await vault.store(refreshToken);
    await _reporter.reportDevice(mode.name, _appVersion);
    return vault;
  }
}
