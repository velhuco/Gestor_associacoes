import 'package:material_ui/material_ui.dart';

import '../../auth/pattern_store.dart';
import '../widgets/pattern_pad.dart';

/// After signing in on a phone with no fingerprint or face: draw an unlock pattern twice.
class PatternSetupScreen extends StatefulWidget {
  const PatternSetupScreen({super.key, required this.onSave, required this.onCancel});
  final Future<void> Function(List<int> dots) onSave;
  final VoidCallback onCancel;

  @override
  State<PatternSetupScreen> createState() => _PatternSetupScreenState();
}

class _PatternSetupScreenState extends State<PatternSetupScreen> {
  List<int>? _first;
  String? _error;
  int _errors = 0;
  bool _busy = false;

  Future<void> _drawn(List<int> dots) async {
    if (_first == null) {
      if (dots.length < minPatternDots) return _fail('Ligue pelo menos $minPatternDots pontos.');
      setState(() {
        _first = dots;
        _error = null;
      });
      return;
    }
    if (!_same(_first!, dots)) {
      setState(() => _first = null);
      return _fail('Os padrões não coincidem. Desenhe de novo.');
    }
    setState(() => _busy = true);
    await widget.onSave(dots);
  }

  void _fail(String m) => setState(() {
        _error = m;
        _errors++;
      });

  static bool _same(List<int> a, List<int> b) => a.length == b.length && Iterable.generate(a.length).every((i) => a[i] == b[i]);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            const SizedBox(height: 24),
            Text('Padrão de desbloqueio', style: t.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Este telemóvel não tem impressão digital nem rosto ativos. '
              'Crie um padrão só para esta aplicação: não use o do telemóvel.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Text(_first == null ? 'Desenhe o padrão' : 'Desenhe o mesmo padrão outra vez', style: t.titleMedium),
            SizedBox(
              height: 24,
              child: _error == null ? null : Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
            const Spacer(),
            PatternPad(key: ValueKey(_first == null), onDone: _drawn, errors: _errors, enabled: !_busy),
            const Spacer(),
            TextButton(onPressed: _busy ? null : widget.onCancel, child: const Text('Cancelar e sair')),
          ]),
        ),
      ),
    );
  }
}
