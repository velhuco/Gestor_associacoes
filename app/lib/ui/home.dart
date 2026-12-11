import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/attendance_repository.dart';
import '../data/offline_queue.dart';
import '../data/sessions_repository.dart';
import 'screens/presencas.dart';
import 'screens/semana.dart';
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
  AttendanceRepository? _attendance;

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
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sem rede. Tente de novo quando tiver ligação.')));
          }
          return;
        }
        if (!context.mounted) return;
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => TreinoExtraScreen(day: day, groups: groups, onCreate: att.addExtra),
        ));
      },
    );
  }
}
