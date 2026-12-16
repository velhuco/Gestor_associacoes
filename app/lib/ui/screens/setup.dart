import 'package:material_ui/material_ui.dart';
import '../../config/club_store.dart';
import '../../config/setup_code.dart';
import 'scan_qr.dart';

/// First run: the coach scans, or types, the club code shown in the web panel.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.onConfigured, this.scan = scanQrCode});
  final void Function(ClubConfig) onConfigured;

  /// Returns the scanned text, or null when cancelled. Replaced in tests.
  final Future<String?> Function(BuildContext) scan;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _ctrl = TextEditingController();
  String? _error;

  Future<void> _scan() async {
    final text = await widget.scan(context);
    if (text == null || !mounted) return;
    _ctrl.text = text.trim();
    await _submit();
  }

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
          const Text('Leia o código QR do clube, ou escreva o código. O administrador encontra-os no painel, em Definições do clube.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Ler código QR'),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _ctrl,
            decoration: InputDecoration(labelText: 'Código do clube', errorText: _error),
            autocorrect: false,
            maxLines: 3,
            minLines: 1,
          ),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: _submit, child: const Text('Continuar')),
        ]),
      ),
    );
  }
}
