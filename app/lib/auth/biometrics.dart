import 'package:local_auth/local_auth.dart';

/// strong: Android Class 3, Face ID / Touch ID. weak: Android Class 2. none: nothing enrolled.
enum BiometricStrength { strong, weak, none }

abstract class Biometrics {
  Future<BiometricStrength> strength();

  /// Biometric prompt only: the device PIN never unlocks the app.
  Future<bool> authenticate();
}

class LocalAuthBiometrics implements Biometrics {
  LocalAuthBiometrics([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();
  final LocalAuthentication _auth;

  @override
  Future<BiometricStrength> strength() async {
    if (!await _auth.isDeviceSupported()) return BiometricStrength.none;
    final types = await _auth.getAvailableBiometrics();
    if (types.isEmpty) return BiometricStrength.none;
    // Android reports strong/weak; iOS reports face/fingerprint, which are always strong.
    if (types.contains(BiometricType.weak) && !types.contains(BiometricType.strong)) return BiometricStrength.weak;
    return BiometricStrength.strong;
  }

  @override
  Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(localizedReason: 'Desbloquear o Gestor de Atletas', biometricOnly: true);
    } on Exception {
      return false;
    }
  }
}
