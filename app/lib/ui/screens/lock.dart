import 'package:material_ui/material_ui.dart';
import '../../auth/lock_controller.dart';
import '../widgets/pattern_pad.dart';

/// Covers the app until the check passes. On a phone with biometrics the prompt opens by itself
/// and the button retries. On one without, the coach types the Authenticator code when the
/// backend can be reached, and draws the app's pattern when it cannot.
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.clubName,
    required this.onUnlock,
    required this.onSignOut,
    this.onPattern,
    this.patternTriesLeft,
    this.useCode,
    this.onCode,
  });
  final String clubName;
  final Future<void> Function() onUnlock;
  final VoidCallback onSignOut;

  /// Set on a phone without biometrics: checks a drawn pattern, true when it opened the app.
  final Future<bool> Function(List<int> dots)? onPattern;
  final Future<int> Function()? patternTriesLeft;

  /// Set on a phone without biometrics: true when the backend answers and the coach has an
  /// Authenticator entry, so the code is asked instead of the pattern.
  final Future<bool> Function()? useCode;
  final Future<CodeOutcome> Function(String code)? onCode;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _code = TextEditingController();
  int _errors = 0;
  bool _busy = false;
  String? _error;

  /// null while checking the connection.
  bool? _codeMode;

  @override
  void initState() {
    super.initState();
    if (widget.onPattern == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onUnlock());
    } else {
      _choose();
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final code = widget.useCode != null && widget.onCode != null && await widget.useCode!();
    if (mounted) setState(() => _codeMode = code);
  }

  Future<void> _wrong(String what) async {
    final left = await widget.patternTriesLeft?.call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _errors++;
      _error = left == null ? '$what errado.' : '$what errado. ${left == 1 ? 'Resta 1 tentativa' : 'Restam $left tentativas'}.';
    });
  }

  Future<void> _submitCode() async {
    final code = _code.text.replaceAll(' ', '');
    if (code.length != 6) return setState(() => _error = 'Escreva os 6 dígitos.');
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.onCode!(code);
    if (!mounted) return;
    _code.clear();
    switch (r) {
      case CodeOutcome.wrong:
        await _wrong('Código');
      case CodeOutcome.offline:
        setState(() {
          _busy = false;
          _codeMode = false;
          _error = 'Sem ligação: use o padrão.';
        });
      case CodeOutcome.ok:
      case CodeOutcome.sessionEnded:
        break; // the app moves on
    }
  }

  Future<void> _drawn(List<int> dots) async {
    setState(() => _busy = true);
    final ok = await widget.onPattern!(dots);
    if (ok || !mounted) return;
    await _wrong('Padrão');
  }

  @override
  Widget build(BuildContext context) {
    final pattern = widget.onPattern != null;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            const Spacer(),
            if (!pattern) const Icon(Icons.fingerprint, size: 72),
            const SizedBox(height: 12),
            Text(widget.clubName, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(switch ((pattern, _codeMode)) {
              (false, _) => 'Desbloqueie com a impressão digital ou o rosto.',
              (true, null) => 'A verificar a ligação…',
              (true, true) => 'Escreva o código de 6 dígitos da app autenticadora.',
              (true, false) => 'Sem internet: desenhe o padrão para desbloquear.',
            }),
            if (pattern) ...[
              SizedBox(
                height: 24,
                child: _error == null ? null : Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
              const SizedBox(height: 8),
              if (_codeMode == null) const CircularProgressIndicator(),
              if (_codeMode == true) ...[
                TextField(
                  key: const Key('unlock-code'),
                  controller: _code,
                  decoration: const InputDecoration(labelText: 'Código de 6 dígitos'),
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: 7,
                  enabled: !_busy,
                  onSubmitted: (_) => _submitCode(),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(onPressed: _busy ? null : _submitCode, child: const Text('Confirmar')),
                ),
              ],
              if (_codeMode == false) PatternPad(onDone: _drawn, errors: _errors, enabled: !_busy),
            ],
            const Spacer(),
            if (!pattern)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(onPressed: widget.onUnlock, child: const Text('Desbloquear')),
              ),
            TextButton(
              onPressed: widget.onSignOut,
              child: Text(_codeMode == false ? 'Esqueci-me do padrão: entrar com email e palavra-passe' : 'Entrar com email e palavra-passe'),
            ),
            const SizedBox(height: 4),
            Text('Bloqueia após ${lockAfter.inMinutes} minutos fora da aplicação.', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}
