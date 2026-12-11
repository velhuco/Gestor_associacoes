import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/measurements_repository.dart';
import '../../../util/pt_format.dart';
import '../../theme.dart';
import '../../widgets/evolution_chart.dart';

/// "Dados biométricos" tab of the athlete record: latest values and indices, evolution chart, history,
/// and "+ Nova medição" at the bottom (only for coaches who may edit this athlete).
class BiometricosTab extends StatefulWidget {
  const BiometricosTab({super.key, required this.athleteId, required this.client, this.repository});
  final String athleteId;
  final SupabaseClient client;

  /// Injected in tests; built from [client] otherwise.
  final MeasurementsRepository? repository;

  @override
  State<BiometricosTab> createState() => _BiometricosTabState();
}

enum _Metric { peso, altura, imc }

/// Error of the Moore et al. (2015) maturity-offset equations, in years.
const phvErrorYears = 0.5;

String _kg(double v) => '${ptDecimal(v)} kg';
String _cm(double v) => '${ptDecimal(v)} cm';
String _years(double v) => '${ptDecimal(v)} anos';

class _BiometricosTabState extends State<BiometricosTab> {
  late final MeasurementsRepository _repo = widget.repository ?? MeasurementsRepository(SupabaseMeasurementsSource(widget.client));
  List<Measurement>? _list;
  bool _failed = false, _canEdit = false;
  String? _formula;
  _Metric _metric = _Metric.peso;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final list = await _repo.history(widget.athleteId);
      if (!mounted) return;
      setState(() => _list = list);
    } on Exception {
      if (mounted) setState(() => _failed = true);
      return;
    }
    // Secondary: without these the tab still shows the data (read-only, plain "Alavanca").
    try {
      final edit = await _repo.canEdit(widget.athleteId);
      final f = await _repo.alavancaFormula();
      if (mounted) {
        setState(() {
          _canEdit = edit;
          _formula = f;
        });
      }
    } on Exception {
      // keep read-only
    }
  }

  Future<void> _newMeasurement() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _NovaMedicao(repo: _repo, athleteId: widget.athleteId),
    );
    if (saved != true || !mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Medição guardada')));
    await _load();
  }

  /// Latest non-empty value of a column, so one partial measurement (e.g. weight only) does not blank the others.
  double? _latest(double? Function(Measurement) f) {
    for (final m in _list!.reversed) {
      final v = f(m);
      if (v != null) return v;
    }
    return null;
  }

  Measurement? _latestWhere(bool Function(Measurement) f) {
    for (final m in _list!.reversed) {
      if (f(m)) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    Widget body;
    if (_failed) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Não foi possível carregar as medições.'),
          TextButton(onPressed: _load, child: const Text('Tentar de novo')),
        ]),
      );
    } else if (list == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (list.isEmpty) {
      body = const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Ainda sem medições.')));
    } else {
      body = ListView(padding: const EdgeInsets.all(12), children: _content(list));
    }
    return SafeArea(
      child: Column(children: [
        Expanded(child: body),
        if (_canEdit && list != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: FilledButton(onPressed: _newMeasurement, child: const Text('+ Nova medição')),
          ),
      ]),
    );
  }

  List<Widget> _content(List<Measurement> list) {
    final latestImc = _latestWhere((m) => m.imc != null);
    final latestPhv = _latestWhere((m) => m.maturityOffset != null);
    final leg = _latestWhere((m) => m.legLengthEffective != null);
    final alavancaLabel = switch (_formula) {
      'esquelico' => 'Alavanca (esquélico)',
      'perna_altura' => 'Alavanca (perna/altura)',
      'manual' => 'Alavanca (manual)',
      _ => 'Alavanca',
    };
    final alavancaDigits = _formula == 'perna_altura' || _formula == 'manual' ? 2 : 1;
    String? fmt(double? v, String Function(double) f) => v == null ? null : f(v);

    return [
      Text('Última medição: ${ptDate(list.last.date)}', style: const TextStyle(color: Brand.mid)),
      const _Heading('Medidas'),
      _Grid([
        _Stat('Peso', fmt(_latest((m) => m.weightKg), _kg)),
        _Stat('Altura', fmt(_latest((m) => m.heightCm), _cm)),
        _Stat('Altura sentado 90º', fmt(_latest((m) => m.sittingHeightCm), _cm)),
        _Stat('Comprimento da perna', fmt(leg?.legLengthEffective, _cm), note: leg != null && leg.legLengthCm == null ? 'calc.' : null),
      ]),
      const _Heading('Índices calculados'),
      _Grid([
        _Stat('IMC', fmt(latestImc?.imc, ptDecimal),
            chip: latestImc?.imcCategoria,
            note: latestImc?.imcZ == null ? null : 'OMS IMC-idade, z = ${ptDecimal(latestImc!.imcZ!)}'),
        _Stat('Índice córmico', fmt(_latest((m) => m.indiceCormico), ptDecimal)),
        _Stat('Índice esquélico', fmt(_latest((m) => m.indiceEsquelico), ptDecimal)),
        _Stat(alavancaLabel, fmt(_latest((m) => m.alavanca), (v) => ptDecimal(v, alavancaDigits))),
        _Stat('Maturação (offset)', latestPhv == null ? null : '${_years(latestPhv.maturityOffset!)} ±${_years(phvErrorYears)}'),
        _Stat('Idade no PHV', fmt(latestPhv?.ageAtPhv, _years), note: latestPhv?.ageAtPhv == null ? null : 'estimativa'),
      ]),
      const Text('Categoria OMS: Magreza acentuada / Magreza / Normal / Excesso de peso / Obesidade (5–19 anos). PHV: Moore et al. 2015.',
          style: TextStyle(color: Brand.mid, fontSize: 12)),
      const _Heading('Evolução'),
      _chart(list),
      const _Heading('Histórico'),
      for (final m in list.reversed) _HistoryRow(m),
    ];
  }

  Widget _chart(List<Measurement> list) {
    final (double? Function(Measurement) pick, String Function(double) label) = switch (_metric) {
      _Metric.peso => ((m) => m.weightKg, _kg),
      _Metric.altura => ((m) => m.heightCm, _cm),
      _Metric.imc => ((m) => m.imc, ptDecimal),
    };
    final pts = [
      for (final m in list)
        if (pick(m) != null) ChartPoint(m.date, pick(m)!),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          SegmentedButton<_Metric>(
            key: const Key('chart-metric'),
            showSelectedIcon: false,
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 44))),
            segments: const [
              ButtonSegment(value: _Metric.peso, label: Text('Peso')),
              ButtonSegment(value: _Metric.altura, label: Text('Altura')),
              ButtonSegment(value: _Metric.imc, label: Text('IMC')),
            ],
            selected: {_metric},
            onSelectionChanged: (s) => setState(() => _metric = s.first),
          ),
          const SizedBox(height: 8),
          if (pts.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Text('Sem valores para mostrar.', style: TextStyle(color: Brand.mid)))
          else
            EvolutionChart(points: pts, latestLabel: label(pts.last.value)),
        ]),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      );
}

/// Two cards per row.
class _Grid extends StatelessWidget {
  const _Grid(this.items);
  final List<Widget> items;
  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < items.length; i += 2)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: items[i]),
              const SizedBox(width: 8),
              Expanded(child: i + 1 < items.length ? items[i + 1] : const SizedBox()),
            ]),
          ),
      ]);
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.chip, this.note});
  final String label;
  final String? value, chip, note;

  @override
  Widget build(BuildContext context) {
    final ok = chip == 'Normal';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Brand.mid, fontSize: 13)),
          const SizedBox(height: 2),
          Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(value ?? '—', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            if (chip != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: ok ? Brand.accentLight : Brand.warnLight, borderRadius: BorderRadius.circular(999)),
                child: Text(chip!, style: TextStyle(fontSize: 12, color: ok ? Brand.accentDeep : Brand.ink)),
              ),
          ]),
          if (note != null) Text(note!, style: const TextStyle(color: Brand.mid, fontSize: 12)),
        ]),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.m);
  final Measurement m;
  @override
  Widget build(BuildContext context) {
    final parts = [
      if (m.weightKg != null) _kg(m.weightKg!),
      if (m.heightCm != null) _cm(m.heightCm!),
      if (m.sittingHeightCm != null) 'sentado ${_cm(m.sittingHeightCm!)}',
      if (m.legLengthCm != null) 'perna ${_cm(m.legLengthCm!)}',
      if (m.imc != null) 'IMC ${ptDecimal(m.imc!)}',
    ];
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Brand.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 96, child: Text(ptDate(m.date), style: const TextStyle(fontWeight: FontWeight.w600))),
        Expanded(child: Text(parts.join(' · '))),
      ]),
    );
  }
}

/// "Nova medição" form, in a bottom sheet. Pops `true` once saved.
class _NovaMedicao extends StatefulWidget {
  const _NovaMedicao({required this.repo, required this.athleteId});
  final MeasurementsRepository repo;
  final String athleteId;
  @override
  State<_NovaMedicao> createState() => _NovaMedicaoState();
}

class _NovaMedicaoState extends State<_NovaMedicao> {
  late DateTime _date = widget.repo.today;
  final _weight = TextEditingController(), _height = TextEditingController();
  final _sitting = TextEditingController(), _leg = TextEditingController();
  Map<String, String> _errors = {};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_weight, _height, _sitting, _leg]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: widget.repo.today,
      helpText: 'Data da medição',
      cancelText: 'Cancelar',
      confirmText: 'OK',
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    final w = parsePtNumber(_weight.text), h = parsePtNumber(_height.text);
    final s = parsePtNumber(_sitting.text), l = parsePtNumber(_leg.text);
    final errors = validateMeasurement(date: _date, weightKg: w, heightCm: h, sittingHeightCm: s, legLengthCm: l, today: widget.repo.today);
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;
    setState(() => _saving = true);
    try {
      await widget.repo.add(widget.athleteId, date: _date, weightKg: w, heightCm: h, sittingHeightCm: s, legLengthCm: l);
      if (mounted) Navigator.of(context).pop(true);
    } on MeasurementInvalid catch (e) {
      if (mounted) setState(() => _errors = e.errors);
    } on Exception {
      if (mounted) setState(() => _errors = {'form': 'Não foi possível guardar. Tente quando tiver rede.'});
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key, String label, TextEditingController c, String range) => TextField(
        key: Key('m-$key'),
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, helperText: range, errorText: _errors[key]),
      );

  @override
  Widget build(BuildContext context) {
    String r((double, double) x, String unit) => '${x.$1.round()}–${x.$2.round()} $unit';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('Nova medição', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 8),
          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: InputDecoration(labelText: 'Data', errorText: _errors['date'], suffixIcon: const Icon(Icons.calendar_today)),
              child: Text(ptDate(_date)),
            ),
          ),
          const SizedBox(height: 10),
          _field('weight', 'Peso (kg)', _weight, r(weightRangeKg, 'kg')),
          const SizedBox(height: 10),
          _field('height', 'Altura (cm)', _height, r(heightRangeCm, 'cm')),
          const SizedBox(height: 10),
          _field('sitting', 'Altura sentado 90º (cm)', _sitting, r(sittingRangeCm, 'cm')),
          const SizedBox(height: 10),
          _field('leg', 'Comprimento da perna (cm, opcional)', _leg, r(legRangeCm, 'cm')),
          const SizedBox(height: 6),
          const Text('Índices calculados automaticamente. Perna em falta = altura − altura sentado.',
              style: TextStyle(color: Brand.mid, fontSize: 12)),
          if (_errors['form'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_errors['form']!, style: const TextStyle(color: Brand.err)),
            ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'A guardar…' : 'Guardar')),
        ]),
      ),
    );
  }
}
