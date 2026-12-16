import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/attendance_repository.dart';
import '../data/offline_queue.dart';
import '../data/sessions_repository.dart';
import '../data/tests_repository.dart';
import 'screens/alertas.dart';
import 'screens/atletas.dart';
import 'screens/exportar.dart';
import 'screens/presencas.dart';
import 'screens/semana.dart';
import 'screens/testes_lote.dart';
import 'screens/treino_extra.dart';
import 'theme.dart';

/// Signed-in part of the app: owns the repositories and sends queued attendance when the app returns.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.client, required this.onSignOut, this.versionSource});
  final SupabaseClient client;
  final VoidCallback onSignOut;
  /// Where the version banner reads the latest and the running version; Supabase + package info by default.
  final VersionSource? versionSource;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late final _sessions = SessionsRepository(SupabaseSessionsSource(widget.client));
  late final _tests = TestsRepository(SupabaseTestsSource(widget.client));
  late final Future<AppUpdate?> _update = checkForUpdate(widget.versionSource ?? SupabaseVersionSource(widget.client));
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
      AlertasScreen(client: widget.client),
      ExportarScreen(client: widget.client, onSignOut: widget.onSignOut),
    ];
    return Scaffold(
      body: Column(children: [
        if (Theme.of(context).platform != TargetPlatform.iOS) // iPhones update through TestFlight / App Store
          SafeArea(bottom: false, child: VersionBanner(check: () => _update)),
        Expanded(child: IndexedStack(index: _tab, children: pages)),
      ]),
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

/// `app_config` and the running app version, for the "Nova versão disponível" banner.
abstract class VersionSource {
  Future<Map<String, String>> appConfig();
  Future<String> currentVersion();
}

class SupabaseVersionSource implements VersionSource {
  SupabaseVersionSource(this._sb);
  final SupabaseClient _sb;

  @override
  Future<Map<String, String>> appConfig() async {
    final rows = await _sb.from('app_config').select('key, value').inFilter('key', ['latest_app_version', 'apk_url']);
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  @override
  Future<String> currentVersion() async => (await PackageInfo.fromPlatform()).version;
}

List<int>? _versionParts(String v) {
  final core = v.trim().replaceFirst(RegExp('^[vV]'), '').split(RegExp('[+-]')).first;
  if (!RegExp(r'^\d+(\.\d+)*$').hasMatch(core)) return null;
  return [for (final p in core.split('.')) int.parse(p)];
}

/// Numeric comparison of `major.minor.patch` (missing parts are 0; pre-release and build suffixes ignored).
/// Negative, zero or positive like [Comparable.compareTo]; null when either is not a version.
int? compareVersions(String a, String b) {
  final x = _versionParts(a), y = _versionParts(b);
  if (x == null || y == null) return null;
  for (var i = 0; i < (x.length > y.length ? x.length : y.length); i++) {
    final c = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
    if (c != 0) return c;
  }
  return 0;
}

/// True only when [latest] is a real version (not 0.0.0) strictly above [current].
bool isNewerVersion(String latest, String current) {
  final l = _versionParts(latest);
  if (l == null || l.every((p) => p == 0)) return false;
  return (compareVersions(latest, current) ?? 0) > 0;
}

class AppUpdate {
  const AppUpdate({required this.latest, required this.current, required this.url});
  final String latest, current;
  final Uri url;
}

/// The update to offer, or null when there is none or anything fails (the banner then stays hidden).
Future<AppUpdate?> checkForUpdate(VersionSource src) async {
  try {
    final cfg = await src.appConfig();
    final latest = cfg['latest_app_version'] ?? '', current = await src.currentVersion();
    final url = Uri.tryParse(cfg['apk_url'] ?? '');
    if (url == null || !(url.isScheme('https') || url.isScheme('http')) || url.host.isEmpty) return null;
    return isNewerVersion(latest, current) ? AppUpdate(latest: latest, current: current, url: url) : null;
  } on Object {
    return null;
  }
}

Future<bool> _openExternal(Uri u) => launchUrl(u, mode: LaunchMode.externalApplication);

/// "Nova versão disponível" with a link to the APK; nothing while checking or when up to date.
class VersionBanner extends StatefulWidget {
  const VersionBanner({super.key, required this.check, this.launcher});
  final Future<AppUpdate?> Function() check;
  final Future<bool> Function(Uri url)? launcher;

  @override
  State<VersionBanner> createState() => _VersionBannerState();
}

class _VersionBannerState extends State<VersionBanner> {
  AppUpdate? _update;

  @override
  void initState() {
    super.initState();
    widget.check().then((u) {
      if (mounted) setState(() => _update = u);
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = _update;
    if (u == null) return const SizedBox.shrink();
    return Material(
      color: Brand.accentLight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(children: [
          const Icon(Icons.system_update, color: Brand.accentDeep),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('Nova versão disponível', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('Versão ${u.latest} (tem a ${u.current})', style: const TextStyle(color: Brand.mid)),
            ]),
          ),
          TextButton(onPressed: () => setState(() => _update = null), child: const Text('Agora não')),
          TextButton(
            onPressed: () async {
              final ok = await (widget.launcher ?? _openExternal)(u.url);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível abrir a ligação.')));
              }
            },
            child: const Text('Descarregar'),
          ),
        ]),
      ),
    );
  }
}
