import 'package:material_ui/material_ui.dart';
import 'config/club_store.dart';
import 'ui/screens/setup.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(GestorAtletasApp(initial: await ClubStore.load()));
}

class GestorAtletasApp extends StatefulWidget {
  const GestorAtletasApp({super.key, this.initial});
  final ClubConfig? initial;

  @override
  State<GestorAtletasApp> createState() => _GestorAtletasAppState();
}

class _GestorAtletasAppState extends State<GestorAtletasApp> {
  late ClubConfig? _club = widget.initial;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gestor de Atletas',
      theme: appTheme(),
      debugShowCheckedModeBanner: false,
      home: _club == null
          ? SetupScreen(onConfigured: (c) => setState(() => _club = c))
          // Sign-in (A2) replaces this placeholder.
          : Scaffold(appBar: AppBar(title: Text(_club!.name)), body: const Center(child: Text('Entrar: sprint A2'))),
    );
  }
}
