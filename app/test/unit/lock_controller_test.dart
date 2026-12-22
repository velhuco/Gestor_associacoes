import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/auth/biometrics.dart';
import 'package:gestor_atletas/auth/lock_controller.dart';
import 'package:gestor_atletas/auth/pattern_store.dart';
import 'package:gestor_atletas/auth/session_keeper.dart';
import 'package:gestor_atletas/auth/token_vault.dart';

class FakeVault implements TokenVault {
  FakeVault(this.mode, [this.token]);
  @override
  final LockMode mode;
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

class FakePatternStore implements PatternStore {
  FakePatternStore([this.dots]);
  List<int>? dots;
  int fails = 0;
  @override
  Future<bool> isSet() async => dots != null;
  @override
  Future<void> save(List<int> d) async {
    dots = d;
    fails = 0;
  }
  @override
  Future<bool> matches(List<int> d) async => dots != null && dots!.join() == d.join();
  @override
  Future<int> failures() async => fails;
  @override
  Future<void> setFailures(int n) async => fails = n;
  @override
  Future<void> clear() async {
    dots = null;
    fails = 0;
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
      final c = LockController(FakeVault(LockMode.strong, 'rt'), FakeBiometrics(BiometricStrength.strong));
      expect(c.state, AppLockState.locked);
    });

    test('unlock on a strong device reads the vault once, with no second prompt', () async {
      final vault = FakeVault(LockMode.strong, 'rt');
      final bio = FakeBiometrics(BiometricStrength.strong);
      final c = LockController(vault, bio);
      expect(await c.unlock(), 'rt');
      expect(c.state, AppLockState.unlocked);
      expect(vault.reads, 1);
      expect(bio.prompts, 0);
    });

    test('unlock on a weak device prompts before reading secure storage', () async {
      final vault = FakeVault(LockMode.weak, 'rt');
      final bio = FakeBiometrics(BiometricStrength.weak, pass: false);
      final c = LockController(vault, bio);
      expect(await c.unlock(), isNull);
      expect(vault.reads, 0);
      expect(c.state, AppLockState.locked);
    });

    test('locks after 5 minutes away', () async {
      final c = LockController(FakeVault(LockMode.strong, 'rt'), FakeBiometrics(BiometricStrength.strong));
      await c.unlock();
      c.onResume(const Duration(minutes: 4, seconds: 59));
      expect(c.state, AppLockState.unlocked);
      c.onResume(const Duration(minutes: 5));
      expect(c.state, AppLockState.locked);
    });

    test('a warm unlock uses the biometric prompt, not the vault', () async {
      final vault = FakeVault(LockMode.strong, 'rt');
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
      final vault = FakeVault(LockMode.weak, 'rt');
      final c = LockController(vault, FakeBiometrics(BiometricStrength.weak, pass: false));
      for (var i = 0; i < 4; i++) {
        await c.unlock();
        expect(c.state, AppLockState.locked);
      }
      await c.unlock();
      expect(c.state, AppLockState.signedOut);
      expect(vault.clears, 1);
    });

    test('biometrics removed from a biometric phone signs out with a message', () async {
      final vault = FakeVault(LockMode.weak, 'rt');
      final c = LockController(vault, FakeBiometrics(BiometricStrength.none));
      await c.unlock();
      expect(c.state, AppLockState.signedOut);
      expect(c.message, biometricsGoneMessage);
      expect(vault.clears, 1);
    });

    test('an auth failure signs out with "A sua sessão terminou. Entre de novo."', () async {
      final vault = FakeVault(LockMode.strong, 'rt');
      final c = LockController(vault, FakeBiometrics(BiometricStrength.strong));
      await c.unlock();
      await c.onAuthFailure();
      expect(c.state, AppLockState.signedOut);
      expect(c.message, 'A sua sessão terminou. Entre de novo.');
      expect(vault.clears, 1);
    });
  });

  group('LockController with a pattern', () {
    const right = [0, 1, 2, 5, 8], wrong = [0, 3, 6, 7, 8];

    test('the right pattern reads the token once and never prompts for biometrics', () async {
      final vault = FakeVault(LockMode.pattern, 'rt');
      final bio = FakeBiometrics(BiometricStrength.none);
      final c = LockController(vault, bio, FakePatternStore(right));
      expect(await c.unlock(), isNull, reason: 'no biometric prompt on a pattern phone');
      expect(c.state, AppLockState.locked);
      expect(await c.unlockWithPattern(right), 'rt');
      expect(c.state, AppLockState.unlocked);
      c.onResume(const Duration(minutes: 5));
      expect(c.state, AppLockState.locked);
      expect(await c.unlockWithPattern(right), isNull, reason: 'warm unlock: the session is in memory');
      expect(c.state, AppLockState.unlocked);
      expect(vault.reads, 1);
      expect(bio.prompts, 0);
    });

    test('a wrong pattern stays locked and does not read the token', () async {
      final vault = FakeVault(LockMode.pattern, 'rt');
      final store = FakePatternStore(right);
      final c = LockController(vault, FakeBiometrics(BiometricStrength.none), store);
      expect(await c.unlockWithPattern(wrong), isNull);
      expect(c.state, AppLockState.locked);
      expect(vault.reads, 0);
      expect(await c.patternTriesLeft(), 4);
    });

    test('five wrong patterns sign out, even across app restarts, and clear token and pattern', () async {
      final vault = FakeVault(LockMode.pattern, 'rt');
      final store = FakePatternStore(right);
      for (var i = 0; i < 4; i++) {
        final c = LockController(vault, FakeBiometrics(BiometricStrength.none), store); // a new process each time
        await c.unlockWithPattern(wrong);
        expect(c.state, AppLockState.locked);
      }
      final c = LockController(vault, FakeBiometrics(BiometricStrength.none), store);
      await c.unlockWithPattern(wrong);
      expect(c.state, AppLockState.signedOut);
      expect(c.message, tooManyFailuresMessage);
      expect(vault.token, isNull);
      expect(store.dots, isNull);
    });

    test('the right pattern resets the count of wrong ones', () async {
      final store = FakePatternStore(right);
      final c = LockController(FakeVault(LockMode.pattern, 'rt'), FakeBiometrics(BiometricStrength.none), store);
      await c.unlockWithPattern(wrong);
      await c.unlockWithPattern(right);
      expect(store.fails, 0);
    });

    test('no saved pattern signs out', () async {
      final c = LockController(FakeVault(LockMode.pattern, 'rt'), FakeBiometrics(BiometricStrength.none), FakePatternStore());
      await c.unlockWithPattern(right);
      expect(c.state, AppLockState.signedOut);
      expect(c.message, sessionEndedMessage);
    });

    test('a right Authenticator code unlocks and resets the count', () async {
      final store = FakePatternStore(right)..fails = 2;
      final c = LockController(FakeVault(LockMode.pattern, 'rt'), FakeBiometrics(BiometricStrength.none), store);
      expect(await c.tokenForCode(), 'rt');
      expect(await c.unlockWithCode(() async => CodeOutcome.ok), isTrue);
      expect(c.state, AppLockState.unlocked);
      expect(store.fails, 0);
      c.onResume(const Duration(minutes: 5));
      expect(await c.unlockWithPattern(right), isNull, reason: 'session already restored by the code path');
    });

    test('wrong codes and wrong patterns count together: 5 sign out', () async {
      final vault = FakeVault(LockMode.pattern, 'rt');
      final store = FakePatternStore(right);
      final c = LockController(vault, FakeBiometrics(BiometricStrength.none), store);
      for (var i = 0; i < 2; i++) {
        expect(await c.unlockWithCode(() async => CodeOutcome.wrong), isFalse);
        await c.unlockWithPattern(wrong);
      }
      expect(c.state, AppLockState.locked);
      expect(await c.patternTriesLeft(), 1);
      await c.unlockWithCode(() async => CodeOutcome.wrong);
      expect(c.state, AppLockState.signedOut);
      expect(vault.token, isNull);
    });

    test('no connection while checking the code stays locked and counts nothing', () async {
      final store = FakePatternStore(right);
      final c = LockController(FakeVault(LockMode.pattern, 'rt'), FakeBiometrics(BiometricStrength.none), store);
      expect(await c.unlockWithCode(() async => CodeOutcome.offline), isFalse);
      expect(c.state, AppLockState.locked);
      expect(store.fails, 0);
    });

    test('a session the server refuses while checking the code signs out', () async {
      final c = LockController(FakeVault(LockMode.pattern, 'rt'), FakeBiometrics(BiometricStrength.none), FakePatternStore(right));
      await c.unlockWithCode(() async => CodeOutcome.sessionEnded);
      expect(c.state, AppLockState.signedOut);
      expect(c.message, sessionEndedMessage);
    });

    test('a biometric phone never takes the code path', () async {
      final c = LockController(FakeVault(LockMode.strong, 'rt'), FakeBiometrics(BiometricStrength.strong));
      expect(await c.tokenForCode(), isNull);
      expect(await c.unlockWithCode(() async => CodeOutcome.ok), isFalse);
      expect(c.state, AppLockState.locked);
    });

    test('signing out forgets the pattern', () async {
      final store = FakePatternStore(right);
      final c = LockController(FakeVault(LockMode.pattern, 'rt'), FakeBiometrics(BiometricStrength.none), store);
      await c.signOut();
      expect(store.dots, isNull);
    });
  });

  group('SessionKeeper', () {
    test('strong device stores in the biometric vault and reports strong', () async {
      final strong = FakeVault(LockMode.strong), weak = FakeVault(LockMode.weak);
      final rep = FakeReporter();
      final k = SessionKeeper(FakeBiometrics(BiometricStrength.strong), (m) => m == LockMode.strong ? strong : weak, rep, '1.2.3');
      final v = await k.saveAfterSignIn('rt1');
      expect(identical(v, strong), isTrue);
      expect(strong.token, 'rt1');
      expect(weak.token, isNull);
      expect(rep.calls, [['strong', '1.2.3']]);
    });

    test('weak device stores in secure storage and reports weak', () async {
      final strong = FakeVault(LockMode.strong), weak = FakeVault(LockMode.weak);
      final rep = FakeReporter();
      final k = SessionKeeper(FakeBiometrics(BiometricStrength.weak), (m) => m == LockMode.strong ? strong : weak, rep, '1.2.3');
      await k.saveAfterSignIn('rt1');
      expect(weak.token, 'rt1');
      expect(strong.token, isNull);
      expect(rep.calls, [['weak', '1.2.3']]);
    });

    test('no biometrics enrolled stores in the pattern vault and reports pattern', () async {
      final vaults = {for (final m in LockMode.values) m: FakeVault(m)};
      final rep = FakeReporter();
      final k = SessionKeeper(FakeBiometrics(BiometricStrength.none), (m) => vaults[m]!, rep, '1.2.3');
      final v = await k.saveAfterSignIn('rt1');
      expect(v.mode, LockMode.pattern);
      expect(vaults[LockMode.pattern]!.token, 'rt1');
      expect(vaults[LockMode.weak]!.token, isNull);
      expect(rep.calls, [['pattern', '1.2.3']]);
    });
  });
}
