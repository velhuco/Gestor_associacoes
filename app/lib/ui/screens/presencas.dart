import 'package:material_ui/material_ui.dart';

import '../../data/attendance_repository.dart';
import '../../data/sessions_repository.dart';
import '../../util/pt_format.dart';
import '../theme.dart';

/// Attendance for one session, opened from Semana. Saves without signal are kept on the phone.
class PresencasScreen extends StatefulWidget {
  const PresencasScreen({super.key, required this.session, required this.repo});
  final SessionView session;
  final AttendanceRepository repo;

  @override
  State<PresencasScreen> createState() => _PresencasScreenState();
}

class _PresencasScreenState extends State<PresencasScreen> {
  List<RosterAthlete>? _roster;
  final Map<String, AttendanceStatus> _marks = {};
  bool _failed = false, _saving = false;
  late bool _pending = widget.repo.pendingSessionIds.contains(widget.session.id);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final r = await widget.repo.roster(widget.session.groupId);
      final m = await widget.repo.marks(widget.session.id);
      if (!mounted) return;
      setState(() {
        _roster = r;
        _marks
          ..clear()
          ..addAll(m);
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final res = await widget.repo.saveAttendance(widget.session.id, Map.of(_marks));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _pending = res == SaveResult.pending;
    });
    if (res == SaveResult.sent) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Presenças guardadas')));
    }
  }

  Future<void> _cancel() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancelar este treino?'),
        content: TextField(controller: reason, autofocus: true, decoration: const InputDecoration(labelText: 'Motivo (ex.: piscina fechada)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancelar o treino')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.repo.cancel(widget.session.id, reason.text.trim());
      if (mounted) Navigator.of(context).maybePop(true);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível cancelar. Tente quando tiver rede.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final roster = _roster;
    final title = '${dayShort[s.day.weekday - 1]} ${ptDate(s.day).substring(0, 5)} · ${ptRange(s)} · ${segmentLabel(s.segment)}';
    return Scaffold(
      appBar: AppBar(title: const Text('Presenças')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(12), children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text([s.groupName, if (s.location != null) s.location!].join(' · ')),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: s.cancelled ? null : _cancel, child: const Text('Cancelar treino')),
                    ),
                  ]),
                ),
              ),
              if (_pending)
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Brand.warnLight, borderRadius: BorderRadius.circular(8)),
                  child: const Row(children: [Icon(Icons.cloud_off, size: 18), SizedBox(width: 8), Text('Por enviar (sem rede)')]),
                ),
              Row(children: [
                const Expanded(child: Text('P = presente · F = falta · J = justificada · Pr = prova', style: TextStyle(color: Brand.mid, fontSize: 12))),
                TextButton(
                  onPressed: roster == null
                      ? null
                      : () => setState(() {
                            for (final a in roster) {
                              _marks[a.id] = AttendanceStatus.present;
                            }
                          }),
                  child: const Text('Todos presentes'),
                ),
              ]),
              if (_failed)
                Row(children: [
                  const Expanded(child: Text('Não foi possível carregar os atletas.')),
                  TextButton(onPressed: _load, child: const Text('Tentar de novo')),
                ])
              else if (roster == null)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (roster.isEmpty)
                const Padding(padding: EdgeInsets.all(12), child: Text('Este grupo não tem atletas.'))
              else
                for (final a in roster)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(a.name, maxLines: 2, overflow: TextOverflow.ellipsis)),
                      for (final st in AttendanceStatus.values)
                        _StatusButton(
                          key: Key('${a.id}-${st.code}'),
                          status: st,
                          selected: _marks[a.id] == st,
                          onTap: () => setState(() => _marks[a.id] = st),
                        ),
                    ]),
                  ),
              const SizedBox(height: 8),
              Text(attendanceSummary(_marks.values), style: const TextStyle(color: Brand.mid)),
              if (roster != null) Text('${roster.length} atletas no grupo', style: const TextStyle(color: Brand.mid, fontSize: 12)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: roster == null || _marks.isEmpty || _saving || s.cancelled ? null : _save,
                child: const Text('Guardar presenças'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({super.key, required this.status, required this.selected, required this.onTap});
  final AttendanceStatus status;
  final bool selected;
  final VoidCallback onTap;

  Color get _on => switch (status) {
        AttendanceStatus.present => Brand.accentDark,
        AttendanceStatus.absent => Brand.err,
        AttendanceStatus.excused => Brand.warn,
        AttendanceStatus.race => const Color(0xFF2F7BBF),
      };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? _on : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: selected ? _on : Brand.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Text(status.code, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? Colors.white : Brand.ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
