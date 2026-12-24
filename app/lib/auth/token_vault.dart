import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// How the app is unlocked on this phone. strong: Android Class 3, Face ID / Touch ID.
/// weak: Android Class 2. pattern: no fingerprint or face, so a pattern drawn in the app.
enum LockMode { strong, weak, pattern }

/// Holds the Supabase refresh token. Nothing else about the session is kept on the phone.
abstract class TokenVault {
  Future<void> store(String refreshToken);
  Future<String?> read();
  Future<void> clear();
  LockMode get mode;
}

const _key = 'refresh_token';

/// strong: the token is encrypted with a Keystore / Keychain key that only a strong biometric opens
/// (one prompt per app process). weak and pattern: encrypted secure storage, with the biometric
/// prompt or the app's own pattern as the gate.
class SecureTokenVault implements TokenVault {
  SecureTokenVault(this.mode) : _storage = FlutterSecureStorage(aOptions: _android(mode), iOptions: _ios(mode));

  @override
  final LockMode mode;
  final FlutterSecureStorage _storage;

  static AndroidOptions _android(LockMode m) => switch (m) {
        LockMode.strong => const AndroidOptions.biometric(
            enforceBiometrics: true,
            biometricType: AndroidBiometricType.strongBiometricOnly,
            storageNamespace: 'vault_strong',
            biometricPromptTitle: 'Desbloquear o Gestor de Atletas',
            biometricPromptSubtitle: 'Use a impressão digital ou o rosto',
            biometricPromptNegativeButton: 'Cancelar',
          ),
        LockMode.weak => const AndroidOptions(storageNamespace: 'vault_weak'),
        LockMode.pattern => const AndroidOptions(storageNamespace: 'vault_pattern'),
      };

  static IOSOptions _ios(LockMode m) => m == LockMode.strong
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
