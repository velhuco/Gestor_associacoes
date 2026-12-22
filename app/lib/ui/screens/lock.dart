import 'package:material_ui/material_ui.dart';
import '../../auth/lock_controller.dart';
import '../widgets/pattern_pad.dart';

/// Covers the app until the check passes. On a phone with biometrics the prompt opens by itself
/// and the button retries; on one without, the coach draws the app's pattern.
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.clubName,
    required this.onUnlock,
    required this.onSignOut,
    this.onPattern,
    this.patternTriesLeft,
  });
  final String clubName;
  final Future<void> Function() onUnlock;
  final VoidCallback onSignOut;

  /// Set on a phone without biometrics: checks a drawn pattern, true when it opened the app.
  final Future<bool> Function(List<int> dots)? onPattern;
  final Future<int> Function()? patternTriesLeft;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  int _errors = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.onPattern == null) WidgetsBinding.instance.addPostFrameCallback((_) => widget.onUnlock());
  }

  Future<void> _drawn(List<int> dots) async {
    setState(() => _busy = true);
    final ok = await widget.onPattern!(dots);
    if (ok || !mounted) return;
    final left = await widget.patternTriesLeft?.call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _errors++;
      _error = left == null ? 'Padrão errado.' : 'Padrão errado. ${left == 1 ? 'Resta 1 tentativa' : 'Restam $left tentativas'}.';
    });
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
            Text(pattern ? 'Desenhe o padrão para desbloquear.' : 'Desbloqueie com a impressão digital ou o rosto.'),
            if (pattern) ...[
              SizedBox(
                height: 24,
                child: _error == null ? null : Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
              const SizedBox(height: 8),
              PatternPad(onDone: _drawn, errors: _errors, enabled: !_busy),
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
              child: Text(pattern ? 'Esqueci-me do padrão: entrar com email e palavra-passe' : 'Entrar com email e palavra-passe'),
            ),
            const SizedBox(height: 4),
            Text('Bloqueia após ${lockAfter.inMinutes} minutos fora da aplicação.', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}
