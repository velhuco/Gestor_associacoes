import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'biometrics.dart';

export 'biometrics.dart' show BiometricStrength;

/// Holds the Supabase refresh token. Nothing else about the session is kept on the phone.
abstract class TokenVault {
  Future<void> store(String refreshToken);
  Future<String?> read();
  Future<void> clear();
  BiometricStrength get strength;
}

const _key = 'refresh_token';

/// strong: the token is encrypted with a Keystore / Keychain key that only a strong biometric opens
/// (one prompt per app process). weak: encrypted secure storage, with the biometric prompt as a gate.
class SecureTokenVault implements TokenVault {
  SecureTokenVault(this.strength) : _storage = FlutterSecureStorage(aOptions: _android(strength), iOptions: _ios(strength));

  @override
  final BiometricStrength strength;
  final FlutterSecureStorage _storage;

  static AndroidOptions _android(BiometricStrength s) => s == BiometricStrength.strong
      ? const AndroidOptions.biometric(
          enforceBiometrics: true,
          biometricType: AndroidBiometricType.strongBiometricOnly,
          storageNamespace: 'vault_strong',
          biometricPromptTitle: 'Desbloquear o Gestor de Atletas',
          biometricPromptSubtitle: 'Use a impressão digital ou o rosto',
          biometricPromptNegativeButton: 'Cancelar',
        )
      : const AndroidOptions(storageNamespace: 'vault_weak');

  static IOSOptions _ios(BiometricStrength s) => s == BiometricStrength.strong
      ? const IOSOptions(
          accessibility: KeychainAccessibility.passcode,
          accessControlFlags: [AccessControlFlag.biometryCurrentSet],
        )
      : const IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device);

  @override
  Future<void> store(String refreshToken) => _storage.write(key: _key, value: refreshToken);

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on Exception {
      return null; // cancelled or failed prompt
    }
  }

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
