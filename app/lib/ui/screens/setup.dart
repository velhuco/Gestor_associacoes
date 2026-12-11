import 'package:material_ui/material_ui.dart';
import '../../config/club_store.dart';
import '../../config/setup_code.dart';

/// First run: the coach types (or, from A2 on, scans) the club code shown in the web panel.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.onConfigured});
  final void Function(ClubConfig) onConfigured;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _ctrl = TextEditingController();
  String? _error;

  Future<void> _submit() async {
    final c = decodeSetupCode(_ctrl.text);
    if (c == null) {
      setState(() => _error = 'Código inválido');
      return;
    }
    await ClubStore.save(c);
    widget.onConfigured(c);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configurar a aplicação')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Escreva o código do clube. O administrador encontra-o no painel, em Definições do clube.'),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            decoration: InputDecoration(labelText: 'Código do clube', errorText: _error),
            autocorrect: false,
            maxLines: 3,
            minLines: 1,
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _submit, child: const Text('Continuar')),
        ]),
      ),
    );
  }
}
