import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_gate.dart';
import 'data/sessions_repository.dart';
import 'ui/screens/semana.dart';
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
          : AuthGate(
              club: _club!,
              // Semana is the start screen after unlock; the tab bar arrives with the second tab (A6).
              home: (context, signOut) => SemanaScreen(
                repo: SessionsRepository(SupabaseSessionsSource(Supabase.instance.client)),
                onSignOut: signOut,
              ),
            ),
    );
  }
}
