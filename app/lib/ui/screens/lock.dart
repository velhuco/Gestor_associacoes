import 'package:material_ui/material_ui.dart';
import '../../auth/lock_controller.dart';

/// Covers the app until a biometric check passes. The prompt opens by itself; the button retries.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.clubName, required this.onUnlock, required this.onSignOut});
  final String clubName;
  final Future<void> Function() onUnlock;
  final VoidCallback onSignOut;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onUnlock());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            const Spacer(),
            const Icon(Icons.fingerprint, size: 72),
            const SizedBox(height: 12),
            Text(widget.clubName, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('Desbloqueie com a impressão digital ou o rosto.'),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(onPressed: widget.onUnlock, child: const Text('Desbloquear')),
            ),
            TextButton(onPressed: widget.onSignOut, child: const Text('Entrar com email e palavra-passe')),
            const SizedBox(height: 4),
            Text('Bloqueia após ${lockAfter.inMinutes} minutos fora da aplicação.', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}
