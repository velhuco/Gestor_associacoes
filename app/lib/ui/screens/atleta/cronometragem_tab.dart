import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/tests_repository.dart';
import '../../../util/pt_format.dart';
import '../../../util/test_value.dart';
import '../../theme.dart';

/// "Cronometragem" tab of the athlete record: race results (imported history; new results are phase 2).
class CronometragemTab extends StatefulWidget {
  const CronometragemTab({super.key, required this.athleteId, required this.client, this.repo});
  final String athleteId;
  final SupabaseClient client;
  final TestsRepository? repo;

  @override
  State<CronometragemTab> createState() => _CronometragemTabState();
}

class _CronometragemTabState extends State<CronometragemTab> {
  late final TestsRepository _repo = widget.repo ?? TestsRepository(SupabaseTestsSource(widget.client));
  List<RaceResult>? _races;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final r = await _repo.raceResults(widget.athleteId);
      if (mounted) setState(() => _races = r);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final races = _races;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Resultados de provas (registo de novas provas na fase 2; histórico importado).', style: TextStyle(color: Brand.mid)),
        const SizedBox(height: 6),
        if (_failed)
          Row(children: [
            const Expanded(child: Text('Não foi possível carregar as provas.')),
            TextButton(onPressed: _load, child: const Text('Tentar de novo')),
          ])
        else if (races == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (races.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Sem resultados de provas.'))
        else
          for (final r in races) _RaceCard(r),
      ]),
    );
  }
}

String _t(double? s) => s == null ? '—' : formatTestValue(s, TestUnit.time);

class _RaceCard extends StatelessWidget {
  const _RaceCard(this.r);
  final RaceResult r;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      if (r.overallSeconds != null) ('Tempo final', _t(r.overallSeconds)),
      if (r.swimSeconds != null || r.t1Seconds != null) ('Natação · T1', '${_t(r.swimSeconds)} · ${_t(r.t1Seconds)}'),
      if (r.bikeSeconds != null || r.t2Seconds != null) ('Ciclismo · T2', '${_t(r.bikeSeconds)} · ${_t(r.t2Seconds)}'),
      if (r.runSeconds != null) ('Corrida', _t(r.runSeconds)),
      if (r.positionOverall != null || r.positionCategory != null)
        ('Classificação', [
          if (r.positionOverall != null) '${ptOrdinal(r.positionOverall!)} geral',
          if (r.positionCategory != null) '${ptOrdinal(r.positionCategory!)} escalão',
        ].join(' · ')),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.eventName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          Text([ptDate(r.date), if (r.distance != null) r.distance!, if (r.category != null) r.category!].join(' · '),
              style: const TextStyle(color: Brand.mid)),
          const SizedBox(height: 6),
          for (final (k, v) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(child: Text(k, style: const TextStyle(color: Brand.mid))),
                Text(v, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
              ]),
            ),
          if (r.notes != null && r.notes!.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.notes!)),
        ]),
      ),
    );
  }
}
