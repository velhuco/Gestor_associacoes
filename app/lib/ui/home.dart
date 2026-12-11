import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/attendance_repository.dart';
import '../data/offline_queue.dart';
import '../data/sessions_repository.dart';
import '../data/tests_repository.dart';
import 'screens/atletas.dart';
import 'screens/presencas.dart';
import 'screens/semana.dart';
import 'screens/testes_lote.dart';
import 'screens/treino_extra.dart';

/// Signed-in part of the app: owns the repositories and sends queued attendance when the app returns.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.client, required this.onSignOut});
  final SupabaseClient client;
  final VoidCallback onSignOut;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late final _sessions = SessionsRepository(SupabaseSessionsSource(widget.client));
  late final _tests = TestsRepository(SupabaseTestsSource(widget.client));
  AttendanceRepository? _attendance;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    OfflineQueue.open().then((q) {
      if (mounted) setState(() => _attendance = AttendanceRepository(SupabaseAttendanceSource(widget.client), q));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _attendance?.flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<List<(String, String)>> _groups() async {
    final rows = await widget.client.from('groups').select('id, name').eq('active', true).order('sort_order');
    return [for (final r in rows) (r['id'] as String, r['name'] as String)];
  }

  @override
  Widget build(BuildContext context) {
    final att = _attendance;
    if (att == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final pages = <Widget>[
      _semana(att),
      AtletasScreen(client: widget.client),
      TestesLoteScreen(repo: _tests),
      const _Soon('Alertas', 'A11'),
      const _Soon('Exportar', 'A11'),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.calendar_view_week), label: 'Semana'),
          NavigationDestination(icon: Icon(Icons.groups), label: 'Atletas'),
          NavigationDestination(icon: Icon(Icons.timer), label: 'Testes'),
          NavigationDestination(icon: Icon(Icons.notifications), label: 'Alertas'),
          NavigationDestination(icon: Icon(Icons.file_download), label: 'Exportar'),
        ],
      ),
    );
  }

  Widget _semana(AttendanceRepository att) {
    return SemanaScreen(
      repo: _sessions,
      onSignOut: widget.onSignOut,
      pendingIds: () => att.pendingSessionIds,
      beforeLoad: () async {
        await att.flush();
      },
      onOpenSession: (s) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PresencasScreen(session: s, repo: att))),
      onAddExtra: (day) async {
        final List<(String, String)> groups;
        try {
          groups = await _groups();
        } on Exception {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sem rede. Tente de novo quando tiver ligação.')));
          }
          return;
        }
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => TreinoExtraScreen(day: day, groups: groups, onCreate: att.addExtra),
        ));
      },
    );
  }
}

class _Soon extends StatelessWidget {
  const _Soon(this.title, this.sprint);
  final String title, sprint;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(child: Text('$title: em construção ($sprint)')),
      );
}
