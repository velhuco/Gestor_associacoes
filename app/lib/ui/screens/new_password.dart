import 'package:material_ui/material_ui.dart';
import '../../auth/auth_repository.dart';

const minPasswordLength = 10;

/// First sign-in with the temporary password handed over by the admin.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key, required this.onSave});
  final Future<void> Function(String password) onSave;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _errA, _errB;
  bool _busy = false;

  Future<void> _submit() async {
    setState(() {
      _errA = _a.text.length < minPasswordLength ? 'Mínimo 10 caracteres' : null;
      _errB = _errA == null && _a.text != _b.text ? 'As palavras-passe não coincidem' : null;
    });
    if (_errA != null || _errB != null) return;
    setState(() => _busy = true);
    try {
      await widget.onSave(_a.text);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _errB = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nova palavra-passe')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              const Text('Escolha uma palavra-passe só sua, com pelo menos 10 caracteres.'),
              const SizedBox(height: 16),
              TextField(controller: _a, obscureText: true, decoration: InputDecoration(labelText: 'Nova palavra-passe', errorText: _errA)),
              const SizedBox(height: 12),
              TextField(controller: _b, obscureText: true, decoration: InputDecoration(labelText: 'Repetir palavra-passe', errorText: _errB)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(onPressed: _busy ? null : _submit, child: const Text('Guardar')),
            ),
          ),
        ]),
      ),
    );
  }
}
