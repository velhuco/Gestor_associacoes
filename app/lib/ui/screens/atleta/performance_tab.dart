import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/tests_repository.dart';
import '../../../util/pt_format.dart';
import '../../../util/test_value.dart';
import '../../theme.dart';
import '../../widgets/evolution_chart.dart';
import '../relatorio.dart';

/// "Performance" tab of the athlete record: "Gráficos de performance" (one chart per test with two or more
/// results) and the PDF export (Simples or Performance).
class PerformanceTab extends StatefulWidget {
  const PerformanceTab({super.key, required this.athleteId, required this.name, required this.client, this.repo});
  final String athleteId, name;
  final SupabaseClient client;
  final TestsRepository? repo;

  @override
  State<PerformanceTab> createState() => _PerformanceTabState();
}

class _PerformanceTabState extends State<PerformanceTab> {
  late final TestsRepository _repo = widget.repo ?? TestsRepository(SupabaseTestsSource(widget.client));
  List<TestHistory>? _tests;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final tests = await _repo.testHistory(widget.athleteId);
      if (mounted) setState(() => _tests = tests);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _export() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => RelatorioScreen(athleteId: widget.athleteId, name: widget.name, client: widget.client)),
      );

  @override
  Widget build(BuildContext context) {
    final tests = _tests;
    if (_failed) {
      return ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          const Expanded(child: Text('Não foi possível carregar os gráficos.')),
          TextButton(onPressed: _load, child: const Text('Tentar de novo')),
        ]),
      ]);
    }
    if (tests == null) return const Center(child: CircularProgressIndicator());
    final charted = [for (final h in tests) if (h.results.length > 1) h];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          const Expanded(child: Text('Gráficos de performance', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          FilledButton.icon(
            key: const Key('export-pdf'),
            style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: _export,
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Exportar PDF'),
          ),
        ]),
        const SizedBox(height: 8),
        if (charted.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Sem gráficos: cada teste precisa de pelo menos dois resultados.', style: TextStyle(color: Brand.mid)),
          )
        else
          for (final h in charted) PerformanceChartCard(key: Key('chart-${h.test.id}'), h: h),
      ]),
    );
  }
}

/// One test of "Gráficos de performance": every result over time, oldest on the left, the latest labelled.
class PerformanceChartCard extends StatelessWidget {
  const PerformanceChartCard({super.key, required this.h});
  final TestHistory h; // two or more results

  @override
  Widget build(BuildContext context) {
    final t = h.test;
    final pts = [for (final r in h.results.reversed) ChartPoint(r.date, r.value)]; // oldest first
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          Text(
            '${ptDate(pts.first.date)} a ${ptDate(pts.last.date)} · ${pts.length} resultados · '
            '${t.better == BetterDir.lower ? 'menor é melhor' : 'maior é melhor'}',
            style: const TextStyle(color: Brand.mid, fontSize: 12),
          ),
          const SizedBox(height: 4),
          EvolutionChart(points: pts, latestLabel: t.format(pts.last.value), height: 140),
          Text('Melhor ${t.format(h.best)} (${ptDate(h.bestDate)})', style: const TextStyle(color: Brand.mid, fontSize: 12)),
        ]),
      ),
    );
  }
}

