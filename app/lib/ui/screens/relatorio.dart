import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/club_store.dart';
import '../../report/athlete_report.dart';
import '../../report/report_loader.dart';
import '../../util/pt_format.dart';
import '../theme.dart';
import '../widgets/evolution_chart.dart';

/// Hands a finished PDF to the system (share sheet, print/save dialog).
typedef ReportOutput = Future<void> Function(Uint8List bytes, String filename);

Future<void> _sharePdf(Uint8List bytes, String filename) => Printing.sharePdf(bytes: bytes, filename: filename);

/// The system print dialog, whose "Guardar como PDF" (Android) / "Guardar em Ficheiros" (iOS) puts the file
/// where the coach can find it.
Future<void> _savePdf(Uint8List bytes, String filename) async {
  await Printing.layoutPdf(onLayout: (_) async => bytes, name: filename);
}

/// Athlete PDF report: choose the period and the content, check the preview, then share or save the PDF.
/// The report never carries NIF, address, emails or medical notes (see [AthleteReportData]).
class RelatorioScreen extends StatefulWidget {
  const RelatorioScreen({
    super.key,
    required this.athleteId,
    required this.name,
    required this.client,
    this.loader,
    this.clubName,
    this.share,
    this.save,
  });
  final String athleteId;
  final String name;
  final SupabaseClient client;
  /// Injected in tests; built from [client] otherwise.
  final ReportLoader? loader;
  /// Injected in tests; the configured club's name otherwise.
  final String? clubName;
  final ReportOutput? share, save;

  @override
  State<RelatorioScreen> createState() => _RelatorioScreenState();
}

class _RelatorioScreenState extends State<RelatorioScreen> {
  late final ReportLoader _loader = widget.loader ?? ReportLoader.supabase(widget.client);
  ReportInputs? _inputs;
  String _club = '';
  bool _failed = false, _busy = false;
  ReportPeriod _period = ReportPeriod.season;
  bool _biometricsOnly = false;
  ReportKind _kind = ReportKind.simple;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final club = widget.clubName ?? (await ClubStore.load())?.name ?? '';
      final inputs = await _loader.fetch(widget.athleteId);
      if (!mounted) return;
      setState(() {
        _club = club;
        _inputs = inputs;
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  AthleteReportData _data(ReportInputs i) =>
      composeReport(i, clubName: _club, today: _loader.today, period: _period, biometricsOnly: _kind == ReportKind.simple && _biometricsOnly, kind: _kind);

  Future<void> _output(ReportOutput out, {String? done}) async {
    final i = _inputs;
    if (i == null || _busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final d = _data(i);
      final bytes = await buildAthleteReport(d);
      await out(bytes, reportFilename(d.firstName, d.lastName, d.generatedOn, kind: d.kind));
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } on Exception {
      messenger.showSnackBar(const SnackBar(content: Text('Não foi possível criar o PDF. Tente de novo.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = _inputs;
    return Scaffold(
      appBar: AppBar(title: const Text('Relatório do atleta')),
      body: _failed
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Não foi possível preparar o relatório.'),
                TextButton(onPressed: _load, child: const Text('Tentar de novo')),
              ]),
            )
          : i == null
              ? const Center(child: CircularProgressIndicator())
              : _body(_data(i)),
    );
  }

  Widget _body(AthleteReportData d) {
    final year = _loader.today.year;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          _selector<ReportKind>('Tipo', _kind, {for (final k in ReportKind.values) k: k.label}, (k) => setState(() => _kind = k),
              key: const Key('report-kind')),
          const SizedBox(height: 4),
          Text(
            _kind == ReportKind.simple
                ? 'Último resultado de cada teste, dados biométricos e assiduidade.'
                : 'Histórico completo de cada teste com gráficos de performance, e dados biométricos.',
            style: const TextStyle(color: Brand.mid, fontSize: 12),
          ),
          if (_kind == ReportKind.simple) ...[
            const SizedBox(height: 8),
            _selector<ReportPeriod>(
              'Período',
              _period,
              {ReportPeriod.season: 'Época $year', ReportPeriod.last12Months: ReportPeriod.last12Months.label},
              _biometricsOnly ? null : (p) => setState(() => _period = p),
            ),
            const SizedBox(height: 8),
            _selector<bool>('Incluir', _biometricsOnly, {false: 'Tudo', true: 'Só biometria'}, (b) => setState(() => _biometricsOnly = b)),
          ],
          const SizedBox(height: 12),
          _ReportPreview(d),
          if (d.minor) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Brand.warnLight, borderRadius: BorderRadius.circular(8)),
              child: const Row(children: [
                Icon(Icons.shield_outlined, color: Brand.warn),
                SizedBox(width: 8),
                Expanded(child: Text(minorWarning)),
              ]),
            ),
          ],
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _busy ? null : () => _output(widget.share ?? _sharePdf),
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Partilhar PDF'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _busy ? null : () => _output(widget.save ?? _savePdf),
                  icon: const Icon(Icons.save_alt),
                  label: const Text('Guardar'),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            const Text('Sem dados privados (NIF, morada, emails) nem notas médicas no relatório.',
                textAlign: TextAlign.center, style: TextStyle(color: Brand.mid, fontSize: 12)),
          ]),
        ),
      ),
    ]);
  }

  Widget _selector<T>(String label, T value, Map<T, String> options, void Function(T)? onChanged, {Key? key}) => Row(key: key, children: [
        SizedBox(width: 72, child: Text(label, style: const TextStyle(color: Brand.mid))),
        Expanded(
          child: SegmentedButton<T>(
            showSelectedIcon: false,
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 44))),
            segments: [for (final e in options.entries) ButtonSegment(value: e.key, label: Text(e.value), enabled: onChanged != null)],
            selected: {value},
            onSelectionChanged: onChanged == null ? null : (s) => onChanged(s.first),
          ),
        ),
      ]);
}

/// The report as it will be in the PDF, built from the same [reportSections].
class _ReportPreview extends StatelessWidget {
  const _ReportPreview(this.d);
  final AthleteReportData d;

  @override
  Widget build(BuildContext context) {
    final subtitle = reportSubtitle(d);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.clubName, style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.accentDeep, fontSize: 16)),
          Text('${d.title} · ${ptDate(d.generatedOn)}', style: const TextStyle(color: Brand.mid, fontSize: 12)),
          const SizedBox(height: 10),
          Text(d.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(color: Brand.mid)),
          if (!d.biometricsOnly) Text('Período: ${d.periodLabel}', style: const TextStyle(color: Brand.mid, fontSize: 12)),
          for (final s in reportSections(d)) ...[
            const SizedBox(height: 12),
            Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.accentDark)),
            const Divider(height: 8),
            if (s.rows.isEmpty && s.empty != null) Text(s.empty!, style: const TextStyle(color: Brand.mid)),
            for (final (label, value) in s.rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: value.isEmpty
                    ? Text(label, style: const TextStyle(color: Brand.mid, fontSize: 12))
                    : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Text(label, style: const TextStyle(color: Brand.mid))),
                        const SizedBox(width: 8),
                        Expanded(child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
                      ]),
              ),
            if (s.title == testHistoryTitle && d.chartTests.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(performanceChartsTitle, style: TextStyle(fontWeight: FontWeight.w700, color: Brand.accentDark)),
              const Divider(height: 8),
              for (final t in d.chartTests) ...[
                const SizedBox(height: 6),
                Text('${t.name} · melhor ${t.best}', style: const TextStyle(fontWeight: FontWeight.w600)),
                EvolutionChart(
                  key: Key('report-chart-${t.name}'),
                  points: [for (final p in t.points) ChartPoint(p.date, p.value)],
                  latestLabel: t.latest,
                  height: 110,
                ),
              ],
            ],
          ],
        ]),
      ),
    );
  }
}
