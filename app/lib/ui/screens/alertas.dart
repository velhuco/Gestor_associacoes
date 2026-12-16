import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/alerts_repository.dart';
import '../../util/lisbon_time.dart';
import '../../util/pt_format.dart';
import '../theme.dart';
import 'atleta/atleta_screen.dart';

enum _Filter { all, expired, expiring }

/// Licences and medical exams expired or expiring within 30 days, for the coach's groups.
class AlertasScreen extends StatefulWidget {
  const AlertasScreen({super.key, required this.client, this.repo, this.now = _utcNow, this.onOpenAthlete});
  final SupabaseClient client;
  /// Injected in tests; built from [client] otherwise.
  final AlertsRepository? repo;
  final DateTime Function() now;
  /// Opens the athlete's record; pushes [AtletaScreen] by default.
  final void Function(String athleteId, String name)? onOpenAthlete;

  static DateTime _utcNow() => DateTime.now().toUtc();

  @override
  State<AlertasScreen> createState() => _AlertasScreenState();
}

class _AlertasScreenState extends State<AlertasScreen> {
  late final AlertsRepository _repo = widget.repo ?? AlertsRepository(SupabaseAlertsSource(widget.client));
  AlertSections? _data;
  DateTime _today = DateTime(2000);
  bool _failed = false;
  _Filter _filter = _Filter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final today = lisbonToday(widget.now());
      final d = await _repo.load(today);
      if (mounted) {
        setState(() {
          _today = today;
          _data = d;
        });
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _open(AlertItem a) {
    final open = widget.onOpenAthlete;
    if (open != null) return open(a.athleteId, a.athleteName);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AtletaScreen(athleteId: a.athleteId, name: a.athleteName, client: widget.client),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      appBar: AppBar(title: const Text('Alertas')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.all(12), children: [
            if (_failed && d == null)
              _Message('Não foi possível carregar os alertas.', action: TextButton(onPressed: _load, child: const Text('Tentar de novo')))
            else if (d == null)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (d.total == 0)
              const _Message('Sem licenças nem exames médicos a expirar nos próximos 30 dias.')
            else ...[
              if (_failed)
                _Message('Não foi possível atualizar.', action: TextButton(onPressed: _load, child: const Text('Tentar de novo'))),
              Wrap(spacing: 6, runSpacing: 6, children: [
                _chip('Todos (${d.total})', _Filter.all),
                _chip('Expirados (${d.expired.length})', _Filter.expired),
                _chip('≤30 dias (${d.expiring.length})', _Filter.expiring),
              ]),
              if (_filter != _Filter.expiring && d.expired.isNotEmpty) ...[
                _heading(context, 'Expirados'),
                for (final a in d.expired) _AlertTile(a, today: _today, onTap: () => _open(a)),
              ],
              if (_filter != _Filter.expired && d.expiring.isNotEmpty) ...[
                _heading(context, 'A expirar (30 dias)'),
                for (final a in d.expiring) _AlertTile(a, today: _today, onTap: () => _open(a)),
              ],
            ],
          ]),
        ),
      ),
    );
  }

  Widget _chip(String label, _Filter f) => ChoiceChip(
        label: Text(label),
        selected: _filter == f,
        onSelected: (_) => setState(() => _filter = f),
      );

  Widget _heading(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _AlertTile extends StatelessWidget {
  const _AlertTile(this.a, {required this.today, required this.onTap});
  final AlertItem a;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = a.daysLeft(today);
    final expired = days < 0;
    return Card(
      child: ListTile(
        minVerticalPadding: 10,
        title: Text(a.athleteName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${a.kind.label} · ${ptDate(a.expiryDate)}'),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: expired ? Brand.errLight : Brand.warnLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(alertDaysLabel(days),
              style: TextStyle(color: expired ? Brand.err : const Color(0xFF8A5A00), fontWeight: FontWeight.w600)),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Brand.mid)),
          ?action,
        ]),
      );
}
