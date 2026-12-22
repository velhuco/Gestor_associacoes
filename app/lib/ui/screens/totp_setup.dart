import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/auth_repository.dart';

/// After the pattern, on a phone without biometrics: add the app to the coach's authenticator app.
/// When the phone has internet the app asks for its code; the pattern is only for when it has none.
class TotpSetupScreen extends StatefulWidget {
  const TotpSetupScreen({super.key, required this.enrol, required this.verify, required this.openLink, required this.onCancel});
  final Future<TotpEnrolment> Function() enrol;

  /// True when the code was right; the caller then moves on.
  final Future<bool> Function(String factorId, String code) verify;
  final Future<bool> Function(String uri) openLink;
  final VoidCallback onCancel;

  @override
  State<TotpSetupScreen> createState() => _TotpSetupScreenState();
}

class _TotpSetupScreenState extends State<TotpSetupScreen> {
  final _code = TextEditingController();
  TotpEnrolment? _enrol;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      final e = await widget.enrol();
      if (mounted) setState(() => _enrol = e);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open() async {
    if (!await widget.openLink(_enrol!.uri) && mounted) {
      setState(() => _error = 'Não foi encontrada uma app autenticadora. Instale o Google Authenticator ou o Microsoft Authenticator, ou copie a chave.');
    }
  }

  Future<void> _confirm() async {
    final code = _code.text.replaceAll(' ', '');
    if (code.length != 6) return setState(() => _error = 'Escreva os 6 dígitos.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (await widget.verify(_enrol!.factorId, code)) return;
      if (mounted) setState(() => _error = 'Código errado. Confirme a hora do telemóvel e tente de novo.');
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = _enrol;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const SizedBox(height: 16),
          Text('Código da app autenticadora', style: t.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Com internet, a aplicação pede o código de 6 dígitos da app autenticadora '
            '(Google Authenticator, Microsoft Authenticator…). Sem internet, pede o padrão.',
          ),
          const SizedBox(height: 16),
          if (e == null && _error == null) const Center(child: CircularProgressIndicator()),
          if (e == null && _error != null)
            TextButton(onPressed: _start, child: const Text('Tentar de novo')),
          if (e != null) ...[
            const Text('1. Adicione o Gestor de Atletas à app autenticadora:'),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _open, child: const Text('Abrir na app autenticadora')),
            const SizedBox(height: 8),
            const Text('Ou escreva esta chave na app autenticadora:'),
            Row(children: [
              Expanded(child: SelectableText(e.secret, key: const Key('totp-secret'), style: const TextStyle(fontFamily: 'monospace'))),
              IconButton(
                tooltip: 'Copiar a chave',
                icon: const Icon(Icons.copy),
                onPressed: () => Clipboard.setData(ClipboardData(text: e.secret)),
              ),
            ]),
            const SizedBox(height: 16),
            const Text('2. Escreva o código que a app autenticadora mostra:'),
            TextField(
              controller: _code,
              decoration: const InputDecoration(labelText: 'Código de 6 dígitos'),
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              maxLength: 7,
              onSubmitted: (_) => _confirm(),
            ),
          ],
          SizedBox(
            height: 40,
            child: _error == null ? null : Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
          if (e != null)
            SizedBox(
              height: 48,
              child: FilledButton(onPressed: _busy ? null : _confirm, child: const Text('Confirmar')),
            ),
          TextButton(onPressed: _busy ? null : widget.onCancel, child: const Text('Cancelar e sair')),
        ]),
      ),
    );
  }
}
