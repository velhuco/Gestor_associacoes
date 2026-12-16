import 'package:material_ui/material_ui.dart';

import '../../data/sessions_repository.dart' show segmentLabel;
import '../../data/tests_repository.dart';
import '../../util/pt_format.dart';
import '../../util/test_value.dart';
import '../theme.dart';

/// Batch test entry: one test, one group, one date, a value per athlete; blank means "did not do it".
class TestesLoteScreen extends StatefulWidget {
  const TestesLoteScreen({super.key, required this.repo});
  final TestsRepository repo;

  @override
  State<TestesLoteScreen> createState() => _TestesLoteScreenState();
}

class _TestesLoteScreenState extends State<TestesLoteScreen> {
  List<TestDef>? _tests;
  List<GroupRef> _groups = const [];
  String? _testId, _groupId;
  late DateTime _date = widget.repo.today();
  List<ComparisonRow>? _rows;
  final _controllers = <String, TextEditingController>{};
  bool _failed = false, _saving = false;

  TestDef? get _test => _tests?.where((t) => t.id == _testId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _loadCatalogue();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCatalogue({String? selectTest}) async {
    setState(() => _failed = false);
    try {
      final tests = await widget.repo.activeTests();
      final groups = _groups.isEmpty ? await widget.repo.groups() : _groups;
      if (!mounted) return;
      setState(() {
        _tests = tests;
        _groups = groups;
        _testId = selectTest ?? _testId ?? tests.firstOrNull?.id;
        _groupId ??= groups.firstOrNull?.id;
      });
      await _loadRows();
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _loadRows() async {
    final t = _testId, g = _groupId;
    if (t == null || g == null) return;
    setState(() => _rows = null);
    try {
      final rows = await widget.repo.groupComparison(t, g);
      rows.sort((a, b) => a.athlete.name.toLowerCase().compareTo(b.athlete.name.toLowerCase()));
      if (!mounted) return;
      setState(() {
        for (final c in _controllers.values) {
          c.dispose();
        }
        _controllers
          ..clear()
          ..addAll({for (final r in rows) r.athlete.id: TextEditingController()});
        _rows = rows;
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Parsed values of the filled cells; null when any filled cell does not parse.
  Map<String, double>? _values() {
    final t = _test;
    if (t == null) return null;
    final out = <String, double>{};
    for (final e in _controllers.entries) {
      final text = e.value.text.trim();
      if (text.isEmpty) continue;
      final v = parseTestValue(text, t.unit);
      if (v == null) return null;
      out[e.key] = v;
    }
    return out;
  }

  Future<void> _save() async {
    final values = _values();
    final t = _testId;
    if (values == null || values.isEmpty || t == null) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final n = await widget.repo.batchSave(t, _date, values);
      messenger.showSnackBar(SnackBar(content: Text(n == 1 ? '1 resultado guardado' : '$n resultados guardados')));
      await _loadRows();
    } on Exception {
      messenger.showSnackBar(const SnackBar(content: Text('Não foi possível guardar. Os valores ficam no ecrã; tente de novo com rede.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate() async {
    final today = widget.repo.today();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
      locale: const Locale('pt', 'PT'),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _createTest() async {
    final created = await showDialog<NewTest>(context: context, builder: (_) => const _NovoTesteDialog());
    if (created == null || !mounted) return;
    try {
      final id = await widget.repo.createTest(created);
      await _loadCatalogue(selectTest: id);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível criar o teste. Tente de novo com rede.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tests = _tests;
    if (_failed && tests == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Registo de testes em lote')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Sem rede. Não foi possível carregar.'),
            TextButton(onPressed: _loadCatalogue, child: const Text('Tentar de novo')),
          ]),
        ),
      );
    }
    if (tests == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final t = _test;
    final values = _values();
    final count = values?.length ?? 0;
    final canSave = values != null && count > 0 && !_saving;
    return Scaffold(
      appBar: AppBar(title: const Text('Registo de testes em lote')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              key: const ValueKey('teste'),
              initialValue: _testId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Teste'),
              items: [
                for (final x in tests)
                  DropdownMenuItem(value: x.id, child: Text('${x.name} (${_segment(x.segment)}, ${_unitName(x.unit)})', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                setState(() => _testId = v);
                _loadRows();
              },
            ),
          ),
        ]),
        Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _createTest, child: const Text('Criar teste…'))),
        DropdownButtonFormField<String>(
          key: const ValueKey('grupo'),
          initialValue: _groupId,
          decoration: const InputDecoration(labelText: 'Grupo'),
          items: [for (final g in _groups) DropdownMenuItem(value: g.id, child: Text(g.name))],
          onChanged: (v) {
            setState(() => _groupId = v);
            _loadRows();
          },
        ),
        const SizedBox(height: 8),
        Row(children: [
          const Text('Data'),
          const SizedBox(width: 12),
          OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: Text(ptDate(_date))),
        ]),
        if (t != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '${t.unit == TestUnit.time ? 'Formato m:ss,d' : 'Formato número${unitSuffix(t.unit)}'} · '
              '${t.better == BetterDir.lower ? 'menor' : 'maior'} é melhor · deixe em branco quem não fez.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (tests.isEmpty) const Text('Ainda não há testes. Crie o primeiro.'),
        if (t != null && _rows == null) const Center(child: CircularProgressIndicator()),
        if (t != null && _rows != null && _rows!.isEmpty) const Text('Este grupo não tem atletas.'),
        if (t != null && _rows != null)
          for (final r in _rows!) _AthleteCell(row: r, test: t, controller: _controllers[r.athlete.id]!, onChanged: () => setState(() {})),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const ValueKey('guardar'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: canSave ? _save : null,
            child: Text(count == 1 ? 'Guardar 1 resultado' : count == 0 ? 'Guardar' : 'Guardar $count resultados'),
          ),
        ),
      ),
    );
  }
}

String _segment(String s) => s == 'outro' ? 'Outro' : segmentLabel(s);

String _unitName(TestUnit u) => switch (u) {
      TestUnit.time => 'tempo',
      TestUnit.distance => 'distância',
      TestUnit.reps => 'repetições',
      TestUnit.points => 'pontos',
      TestUnit.cm => 'cm',
      TestUnit.percent => '%',
    };

class _AthleteCell extends StatelessWidget {
  const _AthleteCell({required this.row, required this.test, required this.controller, required this.onChanged});
  final ComparisonRow row;
  final TestDef test;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final text = controller.text.trim();
    final value = text.isEmpty ? null : parseTestValue(text, test.unit);
    final invalid = text.isNotEmpty && value == null;
    final record = value != null && isNewBest(value, row.best, test.better);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(row.athlete.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            Text(row.best == null ? 'sem resultados' : 'melhor ${test.format(row.best!)}', style: Theme.of(context).textTheme.bodySmall),
            if (record)
              const Chip(
                label: Text('Recorde pessoal', style: TextStyle(color: Colors.white)),
                backgroundColor: Brand.accentDark,
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 130,
          child: TextField(
            key: ValueKey('value-${row.athlete.id}'),
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              hintText: test.unit == TestUnit.time ? 'm:ss,d' : '0',
              errorText: invalid ? formatHint(test.unit) : null,
              errorMaxLines: 2,
            ),
            onChanged: (_) => onChanged(),
          ),
        ),
      ]),
    );
  }
}

class _NovoTesteDialog extends StatefulWidget {
  const _NovoTesteDialog();
  @override
  State<_NovoTesteDialog> createState() => _NovoTesteDialogState();
}

class _NovoTesteDialogState extends State<_NovoTesteDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  String _segment0 = 'natacao';
  TestUnit _unit = TestUnit.time;
  BetterDir _better = BetterDir.lower;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Widget _choices<T>(String label, List<(T, String)> options, T selected, ValueChanged<T> onSelect) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label),
          Wrap(spacing: 6, children: [
            for (final (v, l) in options) ChoiceChip(label: Text(l), selected: v == selected, onSelected: (_) => setState(() => onSelect(v))),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final ok = _name.text.trim().isNotEmpty;
    return AlertDialog(
      title: const Text('Criar teste'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(key: const ValueKey('novo-nome'), controller: _name, decoration: const InputDecoration(labelText: 'Nome'), onChanged: (_) => setState(() {})),
          _choices('Segmento', const [('natacao', 'Natação'), ('ciclismo', 'Ciclismo'), ('corrida', 'Corrida'), ('transicoes', 'Transições'), ('outro', 'Outro')],
              _segment0, (v) => _segment0 = v),
          _choices('Unidade', const [(TestUnit.time, 'Tempo'), (TestUnit.distance, 'Distância (m)'), (TestUnit.reps, 'Repetições'), (TestUnit.points, 'Pontos')],
              _unit, (v) => _unit = v),
          _choices('Melhor', const [(BetterDir.lower, 'Menor'), (BetterDir.higher, 'Maior')], _better, (v) => _better = v),
          TextField(controller: _description, decoration: const InputDecoration(labelText: 'Protocolo (opcional)'), maxLines: 2),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          onPressed: ok
              ? () => Navigator.of(context).pop(NewTest(name: _name.text, segment: _segment0, unit: _unit, better: _better, description: _description.text))
              : null,
          child: const Text('Criar'),
        ),
      ],
    );
  }
}
