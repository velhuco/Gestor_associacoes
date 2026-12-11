import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/attendance_repository.dart';
import '../../../data/athletes_repository.dart';
import '../../../data/sessions_repository.dart' show segmentLabel;
import '../../../util/pt_format.dart';
import '../../theme.dart';

/// "Assiduidade" tab of the athlete record: presence rate, totals and every mark, newest first.
class AssiduidadeTab extends StatefulWidget {
  const AssiduidadeTab({super.key, required this.athleteId, required this.client, this.repo});
  final String athleteId;
  final SupabaseClient client;
  /// Injected in tests; built from [client] otherwise.
  final AthletesRepository? repo;

  @override
  State<AssiduidadeTab> createState() => _AssiduidadeTabState();
}

class _AssiduidadeTabState extends State<AssiduidadeTab> {
  late final AthletesRepository _repo = widget.repo ?? AthletesRepository(SupabaseAthletesSource(widget.client));
  AttendanceHistory? _h;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final h = await _repo.attendance(widget.athleteId);
      if (mounted) setState(() => _h = h);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = _h;
    if (_failed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Não foi possível carregar a assiduidade.'),
          TextButton(onPressed: _load, child: const Text('Tentar de novo')),
        ]),
      );
    }
    if (h == null) return const Center(child: CircularProgressIndicator());
    if (h.entries.isEmpty) return const Center(child: Text('Sem registos de presença.'));
    final rate = h.rate!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(child: Text('Taxa de presença', style: TextStyle(fontWeight: FontWeight.w700))),
                Text('${(rate * 100).round()}%', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Brand.accentDark)),
              ]),
              const SizedBox(height: 4),
              Text(
                'Presente ${h.count(AttendanceStatus.present)} · Falta ${h.count(AttendanceStatus.absent)} · '
                'Justificada ${h.count(AttendanceStatus.excused)} · Prova ${h.count(AttendanceStatus.race)}',
                style: const TextStyle(color: Brand.mid),
              ),
              const SizedBox(height: 2),
              const Text('Presenças e provas sobre todos os treinos marcados.', style: TextStyle(color: Brand.mid, fontSize: 12)),
            ]),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 10, 4, 4),
          child: Text('P = presente · F = falta · J = justificada · Pr = prova', style: TextStyle(color: Brand.mid, fontSize: 12)),
        ),
        for (final e in h.entries)
          Card(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(ptDate(e.day), style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text([if (e.groupName.isNotEmpty) e.groupName, segmentLabel(e.segment)].join(' · '),
                          style: const TextStyle(color: Brand.mid, fontSize: 13)),
                    ]),
                  ),
                  _Code(e.status),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Code extends StatelessWidget {
  const _Code(this.status);
  final AttendanceStatus status;

  @override
  Widget build(BuildContext context) {
    final c = switch (status) {
      AttendanceStatus.present => Brand.accentDark,
      AttendanceStatus.absent => Brand.err,
      AttendanceStatus.excused => Brand.warn,
      AttendanceStatus.race => const Color(0xFF2F7BBF),
    };
    return Container(
      width: 40,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
      child: Text(status.code, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
    );
  }
}
