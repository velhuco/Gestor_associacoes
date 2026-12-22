import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_repository.dart';
import 'auth/biometrics.dart';
import 'auth/lock_controller.dart';
import 'auth/pattern_store.dart';
import 'auth/session_keeper.dart';
import 'auth/token_vault.dart';
import 'config/club_store.dart';
import 'ui/screens/lock.dart';
import 'ui/screens/login.dart';
import 'ui/screens/new_password.dart';
import 'ui/screens/pattern_setup.dart';

const _vaultModeKey = 'vault_mode';

/// Which screen the signed-in part of the app shows: sign-in, pattern setup, new password, lock, offline retry or home.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.club, required this.home});
  final ClubConfig club;
  final Widget Function(BuildContext context, Future<void> Function() signOut) home;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

enum _Stage { loading, signIn, setPattern, newPassword, locked, offline, home }

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  final _biometrics = LocalAuthBiometrics();
  final _pattern = SecurePatternStore();
  late final AuthRepository _repo;
  LockController? _lock;
  _Stage _stage = _Stage.loading;
  String? _message;
  String? _pendingToken;
  DateTime? _pausedAt;
  final _subs = <StreamSubscription<void>>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    await Supabase.initialize(
      url: widget.club.url,
      publishableKey: widget.club.key,
      // Nothing about the session is written to plain storage: the refresh token lives only in the vault.
      authOptions: const FlutterAuthClientOptions(localStorage: EmptyLocalStorage()),
    );
    _repo = AuthRepository(Supabase.instance.client);
    _subs.add(_repo.tokenChanges.listen((t) {
      if (_mode != null) _vaultFor(_mode!).store(t);
    }));
    _subs.add(_repo.sessionEnded.listen((_) {
      if (_stage == _Stage.home) _ended();
    }));
    final mode = (await SharedPreferences.getInstance()).getString(_vaultModeKey);
    final known = LockMode.values.where((m) => m.name == mode);
    if (known.isEmpty) return _show(_Stage.signIn);
    _useVault(known.first);
    _show(_Stage.locked);
  }

  LockMode? _mode;
  bool _mustChangePassword = false;
  TokenVault _vaultFor(LockMode m) => SecureTokenVault(m);

  void _useVault(LockMode m) {
    _mode = m;
    _lock?.removeListener(_onLock);
    _lock = LockController(_vaultFor(m), _biometrics, m == LockMode.pattern ? _pattern : null)..addListener(_onLock);
  }

  void _onLock() {
    final l = _lock!;
    if (l.state == AppLockState.locked && _stage == _Stage.home) _show(_Stage.locked);
    if (l.state == AppLockState.signedOut) _toSignIn(l.message);
  }

  Future<void> _unlock() async {
    final token = await _lock!.unlock();
    if (_lock!.state != AppLockState.unlocked) return;
    if (token == null) return _show(_Stage.home); // warm unlock: the session is still in memory
    await _restore(token);
  }

  /// True when the pattern opened the app.
  Future<bool> _unlockWithPattern(List<int> dots) async {
    final token = await _lock!.unlockWithPattern(dots);
    if (_lock!.state != AppLockState.unlocked) return false;
    if (token == null) {
      _show(_Stage.home);
    } else {
      await _restore(token);
    }
    return true;
  }

  Future<void> _restore(String token) async {
    try {
      await _repo.restore(token);
      _pendingToken = null;
      _show(_Stage.home);
    } on SessionEnded {
      await _lock!.onAuthFailure();
    } on Offline catch (e) {
      _pendingToken = token;
      _message = e.message;
      _show(_Stage.offline);
    }
  }

  Future<void> _signIn(String email, String password) async {
    final res = await _repo.signIn(email, password);
    final keeper = SessionKeeper(_biometrics, _vaultFor, _repo, (await PackageInfo.fromPlatform()).version);
    final vault = await keeper.saveAfterSignIn(res.refreshToken);
    _useVault(vault.mode);
    _mustChangePassword = res.mustChangePassword;
    _message = null;
    // No fingerprint or face: the coach draws the app's pattern first. The mode is saved only
    // once the pattern is, so an app closed half-way through starts again at sign-in.
    if (vault.mode == LockMode.pattern) return _show(_Stage.setPattern);
    await _signedIn();
  }

  Future<void> _savePattern(List<int> dots) async {
    await _pattern.save(dots);
    await _signedIn();
  }

  Future<void> _signedIn() async {
    await (await SharedPreferences.getInstance()).setString(_vaultModeKey, _mode!.name);
    _lock!.signedIn();
    _show(_mustChangePassword ? _Stage.newPassword : _Stage.home);
  }

  Future<void> _changePassword(String p) async {
    await _repo.changePassword(p);
    _show(_Stage.home);
  }

  Future<void> _signOut() async {
    await _repo.signOut();
    await _lock?.signOut();
    _toSignIn(null);
  }

  Future<void> _ended() async => _lock?.onAuthFailure();

  Future<void> _toSignIn(String? message) async {
    await (await SharedPreferences.getInstance()).remove(_vaultModeKey);
    _message = message;
    _show(_Stage.signIn);
  }

  void _show(_Stage s) {
    if (mounted) setState(() => _stage = s);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _pausedAt ??= DateTime.now();
    if (state == AppLifecycleState.resumed && _pausedAt != null) {
      _lock?.onResume(DateTime.now().difference(_pausedAt!));
      _pausedAt = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _subs) {
      s.cancel();
    }
    _lock?.removeListener(_onLock);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_stage) {
      _Stage.loading => const Scaffold(body: Center(child: CircularProgressIndicator())),
      _Stage.signIn => LoginScreen(clubName: widget.club.name, message: _message, onSignIn: _signIn),
      _Stage.newPassword => NewPasswordScreen(onSave: _changePassword),
      _Stage.setPattern => PatternSetupScreen(onSave: _savePattern, onCancel: _signOut),
      _Stage.locked => LockScreen(
          clubName: widget.club.name,
          onUnlock: _unlock,
          onSignOut: _signOut,
          onPattern: _mode == LockMode.pattern ? _unlockWithPattern : null,
          patternTriesLeft: _mode == LockMode.pattern ? _lock!.patternTriesLeft : null,
        ),
      _Stage.offline => Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                const Spacer(),
                Text(_message ?? ''),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(onPressed: () => _restore(_pendingToken!), child: const Text('Tentar de novo')),
                ),
              ]),
            ),
          ),
        ),
      _Stage.home => widget.home(context, _signOut),
    };
  }
}
