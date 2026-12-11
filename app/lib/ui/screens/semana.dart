import 'package:material_ui/material_ui.dart';

import '../../data/sessions_repository.dart';
import '../../util/lisbon_time.dart';
import '../theme.dart';

/// Start screen after unlock: the club timetable for one week, today's sessions first.
class SemanaScreen extends StatefulWidget {
  const SemanaScreen({
    super.key,
    required this.repo,
    this.now = _utcNow,
    this.onSignOut,
    this.onOpenSession,
    this.onAddExtra,
    this.pendingIds,
    this.beforeLoad,
  });
  final SessionsRepository repo;
  final DateTime Function() now;
  final VoidCallback? onSignOut;
  final Future<void> Function(SessionView session)? onOpenSession;
  final Future<void> Function(DateTime day)? onAddExtra;
  /// Sessions whose attendance is still on the phone, waiting for signal.
  final Set<String> Function()? pendingIds;
  /// Runs before each load, e.g. to send queued attendance.
  final Future<void> Function()? beforeLoad;

  static DateTime _utcNow() => DateTime.now().toUtc();

  @override
  State<SemanaScreen> createState() => _SemanaScreenState();
}

class _SemanaScreenState extends State<SemanaScreen> {
  late DateTime _today = lisbonToday(widget.now());
  late DateTime _monday = mondayOf(_today);
  late DateTime _selected = _today;
  Set<String>? _mine; // the coach's groups; null when they have none
  bool _all = false;
  List<SessionView>? _week;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  Future<void> _load({bool first = false}) async {
    setState(() => _failed = false);
    try {
      await widget.beforeLoad?.call();
      if (first) {
        _mine = await widget.repo.defaultGroups();
        _all = _mine == null;
      }
      final w = await widget.repo.week(_monday, groupIds: _all ? null : _mine);
      if (mounted) setState(() => _week = w);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _moveWeek(int weeks) {
    _today = lisbonToday(widget.now());
    _monday = _monday.add(Duration(days: 7 * weeks));
    _selected = mondayOf(_today) == _monday ? _today : _monday;
    _week = null;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final week = _week;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Semana'),
        actions: [
          PopupMenuButton<bool>(
            initialValue: _all,
            onSelected: (all) {
              setState(() => _all = all);
              _load();
            },
            itemBuilder: (_) => [
              if (_mine != null) const PopupMenuItem(value: false, child: Text('Os meus grupos')),
              const PopupMenuItem(value: true, child: Text('Todos os grupos')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [Text(_all ? 'Todos os grupos' : 'Os meus grupos'), const Icon(Icons.arrow_drop_down)]),
            ),
          ),
          if (widget.onSignOut != null)
            PopupMenuButton<String>(
              tooltip: 'Mais',
              onSelected: (_) => widget.onSignOut!(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'sair', child: Text('Sair'))],
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.all(12), children: [
            Row(children: [
              IconButton(tooltip: 'Semana anterior', icon: const Icon(Icons.chevron_left), onPressed: () => _moveWeek(-1)),
              Expanded(child: Text(weekTitle(_monday), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))),
              IconButton(tooltip: 'Semana seguinte', icon: const Icon(Icons.chevron_right), onPressed: () => _moveWeek(1)),
            ]),
            _DayStrip(monday: _monday, selected: _selected, week: week ?? const [], onSelect: (d) => setState(() => _selected = d)),
            const SizedBox(height: 8),
            if (_failed)
              _Message('Não foi possível carregar o horário.', action: TextButton(onPressed: _load, child: const Text('Tentar de novo')))
            else if (week == null)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else
              for (final sec in weekSections(week, selected: _selected, today: _today)) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                  child: Text(sec.title, style: Theme.of(context).textTheme.titleMedium),
                ),
                if (sec.sessions.isEmpty) const _Message('Sem treinos neste dia.'),
                for (final s in sec.sessions)
                  _SessionCard(
                    s,
                    now: widget.now(),
                    pending: widget.pendingIds?.call().contains(s.id) ?? false,
                    onTap: widget.onOpenSession == null || s.cancelled
                        ? null
                        : () async {
                            await widget.onOpenSession!(s);
                            _load();
                          },
                  ),
              ],
            if (widget.onAddExtra != null && week != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Treino extra'),
                  onPressed: () async {
                    await widget.onAddExtra!(_selected);
                    _load();
                  },
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.monday, required this.selected, required this.week, required this.onSelect});
  final DateTime monday, selected;
  final List<SessionView> week;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < 7; i++)
        Builder(builder: (context) {
          final d = monday.add(Duration(days: i));
          final on = d == selected;
          final has = week.any((s) => s.day == d && !s.cancelled);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: on ? Brand.accentDeep : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? Brand.accentDeep : Brand.line)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelect(d),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(dayShort[i], style: TextStyle(fontSize: 11, color: on ? Colors.white : Brand.ink)),
                      Text('${d.day}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: on ? Colors.white : Brand.ink)),
                      Text(has ? '•' : ' ', style: TextStyle(height: .8, color: on ? Brand.accent : Brand.accentDark)),
                    ]),
                  ),
                ),
              ),
            ),
          );
        }),
    ]);
  }
}

({Color border, Color fill}) _segmentColours(String? s) => switch (s) {
      'natacao' => (border: const Color(0xFF2F7BBF), fill: const Color(0xFFEAF2FA)),
      'ciclismo' => (border: Brand.warn, fill: Brand.warnLight),
      _ => (border: Brand.accentDark, fill: Brand.accentLight),
    };

class _SessionCard extends StatelessWidget {
  const _SessionCard(this.s, {required this.now, this.pending = false, this.onTap});
  final SessionView s;
  final DateTime now;
  final bool pending;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = _segmentColours(s.segment);
    final strike = s.cancelled ? const TextStyle(decoration: TextDecoration.lineThrough) : null;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Opacity(
              opacity: s.cancelled ? .55 : 1,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(8), border: Border(left: BorderSide(color: c.border, width: 4))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${ptRange(s)} · ${segmentLabel(s.segment)}', style: const TextStyle(fontWeight: FontWeight.w700).merge(strike)),
                  Text([s.groupName, if (s.location != null && s.location!.isNotEmpty) s.location!].join(' · '), style: strike),
                ]),
              ),
            ),
            if (s.cancelled || s.isNow(now) || pending) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (s.cancelled) const _Chip('Cancelado', Brand.errLight, Color(0xFFA52A2A)),
                if (s.cancelled && s.notes != null) Text(s.notes!, style: const TextStyle(color: Brand.mid)),
                if (s.isNow(now)) const _Chip('Agora', Brand.warnLight, Color(0xFF8A5A00)),
                if (pending) const _Chip('Por enviar (sem rede)', Brand.warnLight, Color(0xFF8A5A00)),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
      );
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(children: [Expanded(child: Text(text, style: const TextStyle(color: Brand.mid))), ?action]),
      );
}
