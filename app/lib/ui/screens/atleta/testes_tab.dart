import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/sessions_repository.dart' show segmentLabel;
import '../../../data/tests_repository.dart';
import '../../../util/pt_format.dart';
import '../../../util/test_value.dart';
import '../../theme.dart';
import '../../widgets/evolution_chart.dart';
import '../comparacao_grupo.dart';

String _segment(String s) => s == 'outro' ? 'Outro' : segmentLabel(s);

/// "Testes" tab of the athlete record: "Gráficos de performance" (one chart per test with two or more results),
/// results per test (latest, best, history), coach assessments 1–5, and the way into the group comparison.
class TestesTab extends StatefulWidget {
  const TestesTab({super.key, required this.athleteId, required this.client, this.repo});
  final String athleteId;
  final SupabaseClient client;
  final TestsRepository? repo;

  @override
  State<TestesTab> createState() => _TestesTabState();
}

class _TestesTabState extends State<TestesTab> {
  late final TestsRepository _repo = widget.repo ?? TestsRepository(SupabaseTestsSource(widget.client));
  List<TestHistory>? _tests;
  List<Assessment>? _assessments;
  String? _groupId;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final (tests, assessments, groupId) =
          await (_repo.testHistory(widget.athleteId), _repo.assessments(widget.athleteId), _repo.athleteGroupId(widget.athleteId)).wait;
      if (!mounted) return;
      setState(() {
        _tests = tests;
        _assessments = assessments;
        _groupId = groupId;
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _compare(TestDef t) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ComparacaoGrupoScreen(repo: _repo, test: t, groupId: _groupId)));
  }

  Future<void> _addAssessment() async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _AssessmentDialog(repo: _repo, athleteId: widget.athleteId));
    if (saved != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Avaliação guardada')));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final tests = _tests, assessments = _assessments;
    if (_failed) {
      return ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          const Expanded(child: Text('Não foi possível carregar os testes.')),
          TextButton(onPressed: _load, child: const Text('Tentar de novo')),
        ]),
      ]);
    }
    if (tests == null || assessments == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        if (tests.any((h) => h.results.length > 1)) ...[
          const Text('Gráficos de performance', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          for (final h in tests)
            if (h.results.length > 1) PerformanceChartCard(key: Key('chart-${h.test.id}'), h: h),
          const SizedBox(height: 16),
        ],
        const Text('Resultados de testes', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        if (tests.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Sem resultados de testes.'))
        else
          for (final h in tests) _TestCard(key: Key('test-${h.test.id}'), h: h, onCompare: () => _compare(h.test)),
        const SizedBox(height: 16),
        const Text('Avaliações do treinador (1–5)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        if (assessments.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Sem avaliações.'))
        else
          for (final seg in assessmentSegments)
            if (assessments.any((a) => a.segment == seg))
              _AssessmentRow(key: Key('assess-$seg'), segment: seg, list: [for (final a in assessments) if (a.segment == seg) a]),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: _addAssessment,
            child: const Text('+ Avaliação'),
          ),
        ),
      ]),
    );
  }
}

class _TestCard extends StatelessWidget {
  const _TestCard({super.key, required this.h, required this.onCompare});
  final TestHistory h;
  final VoidCallback onCompare;

  @override
  Widget build(BuildContext context) {
    final t = h.test;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          Text(
            '${_segment(t.segment)} · ${t.better == BetterDir.lower ? 'menor é melhor' : 'maior é melhor'}${t.archived ? ' · arquivado' : ''}',
            style: const TextStyle(color: Brand.mid),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Último ${t.format(h.latest)} · ${ptDate(h.latestDate)}'),
            Chip(
              label: Text('Melhor ${t.format(h.best)}'),
              backgroundColor: Brand.accentLight,
              side: BorderSide.none,
              visualDensity: VisualDensity.compact,
            ),
            if (h.isPersonalBest)
              const Chip(
                label: Text('Recorde pessoal', style: TextStyle(color: Colors.white)),
                backgroundColor: Brand.accentDark,
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
          ]),
          if (h.results.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                [for (final r in h.results) '${ptDate(r.date)}  ${t.format(r.value)}'].join('\n'),
                style: const TextStyle(color: Brand.mid, fontSize: 13),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: onCompare,
              child: const Text('Comparar no grupo'),
            ),
          ),
        ]),
      ),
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

String _dots(int score) => '${'●' * score}${'○' * (5 - score)}';

class _AssessmentRow extends StatelessWidget {
  const _AssessmentRow({super.key, required this.segment, required this.list});
  final String segment;
  final List<Assessment> list; // newest first

  @override
  Widget build(BuildContext context) {
    final last = list.first;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Brand.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_segment(segment), style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(_dots(last.score), semanticsLabel: '${last.score} em 5', style: const TextStyle(color: Brand.accentDark, letterSpacing: 2)),
        ]),
        Text('${last.score}/5 · ${ptDate(last.date)}', style: const TextStyle(color: Brand.mid, fontSize: 13)),
        if (last.comment != null) Text(last.comment!),
        if (list.length > 1)
          Text('Anteriores: ${[for (final a in list.skip(1)) '${a.score}/5 (${ptDate(a.date)})'].join(' · ')}',
              style: const TextStyle(color: Brand.mid, fontSize: 12)),
      ]),
    );
  }
}

/// New assessment: one of the four segments and a score that can only be 1 to 5.
class _AssessmentDialog extends StatefulWidget {
  const _AssessmentDialog({required this.repo, required this.athleteId});
  final TestsRepository repo;
  final String athleteId;

  @override
  State<_AssessmentDialog> createState() => _AssessmentDialogState();
}

class _AssessmentDialogState extends State<_AssessmentDialog> {
  String? _segment;
  int? _score;
  final _comment = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repo.saveAssessment(widget.athleteId, _segment!, _score!, _comment.text);
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.code == '42501' ? 'Sem permissão para avaliar atletas deste grupo.' : 'Não foi possível guardar a avaliação.';
        });
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Não foi possível guardar a avaliação. Verifique a rede.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _segment != null && _score != null && !_saving;
    return AlertDialog(
      title: const Text('Nova avaliação'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Segmento', style: TextStyle(color: Brand.mid)),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in assessmentSegments)
              ChoiceChip(
                key: Key('segment-$s'),
                label: Text(segmentLabel(s)),
                selected: _segment == s,
                onSelected: (_) => setState(() => _segment = s),
              ),
          ]),
          const SizedBox(height: 12),
          const Text('Nota (1 a 5)', style: TextStyle(color: Brand.mid)),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var n = 1; n <= 5; n++)
              ChoiceChip(
                key: Key('score-$n'),
                label: Text('$n'),
                selected: _score == n,
                onSelected: (_) => setState(() => _score = n),
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('assess-comment'),
            controller: _comment,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'Comentário (opcional)'),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Brand.err))),
        ]),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: ready ? _save : null,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
