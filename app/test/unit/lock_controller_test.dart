import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/auth/biometrics.dart';
import 'package:gestor_atletas/auth/lock_controller.dart';
import 'package:gestor_atletas/auth/session_keeper.dart';
import 'package:gestor_atletas/auth/token_vault.dart';

class FakeVault implements TokenVault {
  FakeVault(this.strength, [this.token]);
  @override
  final BiometricStrength strength;
  String? token;
  int clears = 0, reads = 0;
  bool failRead = false;
  @override
  Future<void> store(String refreshToken) async => token = refreshToken;
  @override
  Future<String?> read() async {
    reads++;
    return failRead ? null : token;
  }
  @override
  Future<void> clear() async {
    clears++;
    token = null;
  }
}

class FakeBiometrics implements Biometrics {
  FakeBiometrics(this.level, {this.pass = true});
  BiometricStrength level;
  bool pass;
  int prompts = 0;
  @override
  Future<BiometricStrength> strength() async => level;
  @override
  Future<bool> authenticate() async {
    prompts++;
    return pass;
  }
}

class FakeReporter implements DeviceReporter {
  final calls = <List<String>>[];
  @override
  Future<void> reportDevice(String mode, String appVersion) async => calls.add([mode, appVersion]);
}

void main() {
  group('LockController', () {
    test('a fresh controller starts locked (app killed during the prompt)', () {
      final c = LockController(FakeVault(BiometricStrength.strong, 'rt'), FakeBiometrics(BiometricStrength.strong));
      expect(c.state, AppLockState.locked);
    });

    test('unlock on a strong device reads the vault once, with no second prompt', () async {
      final vault = FakeVault(BiometricStrength.strong, 'rt');
      final bio = FakeBiometrics(BiometricStrength.strong);
      final c = LockController(vault, bio);
      expect(await c.unlock(), 'rt');
      expect(c.state, AppLockState.unlocked);
      expect(vault.reads, 1);
      expect(bio.prompts, 0);
    });

    test('unlock on a weak device prompts before reading secure storage', () async {
      final vault = FakeVault(BiometricStrength.weak, 'rt');
      final bio = FakeBiometrics(BiometricStrength.weak, pass: false);
      final c = LockController(vault, bio);
      expect(await c.unlock(), isNull);
      expect(vault.reads, 0);
      expect(c.state, AppLockState.locked);
    });

    test('locks after 5 minutes away', () async {
      final c = LockController(FakeVault(BiometricStrength.strong, 'rt'), FakeBiometrics(BiometricStrength.strong));
      await c.unlock();
      c.onResume(const Duration(minutes: 4, seconds: 59));
      expect(c.state, AppLockState.unlocked);
      c.onResume(const Duration(minutes: 5));
      expect(c.state, AppLockState.locked);
    });

    test('a warm unlock uses the biometric prompt, not the vault', () async {
      final vault = FakeVault(BiometricStrength.strong, 'rt');
      final bio = FakeBiometrics(BiometricStrength.strong);
      final c = LockController(vault, bio);
      await c.unlock();
      c.onResume(const Duration(minutes: 6));
      await c.unlock();
      expect(c.state, AppLockState.unlocked);
      expect(vault.reads, 1);
      expect(bio.prompts, 1);
    });

    test('five failures sign out and clear the vault', () async {
      final vault = FakeVault(BiometricStrength.weak, 'rt');
      final c = LockController(vault, FakeBiometrics(BiometricStrength.weak, pass: false));
      for (var i = 0; i < 4; i++) {
        await c.unlock();
        expect(c.state, AppLockState.locked);
      }
      await c.unlock();
      expect(c.state, AppLockState.signedOut);
      expect(vault.clears, 1);
    });

    test('no biometrics enrolled signs out with a message', () async {
      final vault = FakeVault(BiometricStrength.weak, 'rt');
      final c = LockController(vault, FakeBiometrics(BiometricStrength.none));
      await c.unlock();
      expect(c.state, AppLockState.signedOut);
      expect(c.message, 'Ative a impressão digital ou o rosto no telemóvel para usar a aplicação.');
      expect(vault.clears, 1);
    });

    test('an auth failure signs out with "A sua sessão terminou. Entre de novo."', () async {
      final vault = FakeVault(BiometricStrength.strong, 'rt');
      final c = LockController(vault, FakeBiometrics(BiometricStrength.strong));
      await c.unlock();
      await c.onAuthFailure();
      expect(c.state, AppLockState.signedOut);
      expect(c.message, 'A sua sessão terminou. Entre de novo.');
      expect(vault.clears, 1);
    });
  });

  group('SessionKeeper', () {
    test('strong device stores in the biometric vault and reports strong', () async {
      final strong = FakeVault(BiometricStrength.strong), weak = FakeVault(BiometricStrength.weak);
      final rep = FakeReporter();
      final k = SessionKeeper(FakeBiometrics(BiometricStrength.strong), (s) => s == BiometricStrength.strong ? strong : weak, rep, '1.2.3');
      final v = await k.saveAfterSignIn('rt1');
      expect(identical(v, strong), isTrue);
      expect(strong.token, 'rt1');
      expect(weak.token, isNull);
      expect(rep.calls, [['strong', '1.2.3']]);
    });

    test('weak device stores in secure storage and reports weak', () async {
      final strong = FakeVault(BiometricStrength.strong), weak = FakeVault(BiometricStrength.weak);
      final rep = FakeReporter();
      final k = SessionKeeper(FakeBiometrics(BiometricStrength.weak), (s) => s == BiometricStrength.strong ? strong : weak, rep, '1.2.3');
      await k.saveAfterSignIn('rt1');
      expect(weak.token, 'rt1');
      expect(strong.token, isNull);
      expect(rep.calls, [['weak', '1.2.3']]);
    });

    test('no biometrics enrolled refuses to store the token', () async {
      final weak = FakeVault(BiometricStrength.weak);
      final k = SessionKeeper(FakeBiometrics(BiometricStrength.none), (_) => weak, FakeReporter(), '1.2.3');
      await expectLater(k.saveAfterSignIn('rt1'), throwsA(isA<NoBiometricsException>()));
      expect(weak.token, isNull);
    });
  });
}
