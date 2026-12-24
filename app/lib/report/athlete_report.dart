import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/athletes_repository.dart' show foldAccents;
import '../util/pt_format.dart';

/// A measured value and the day it was measured.
class ReportValue {
  const ReportValue(this.value, this.date);
  final double value;
  final DateTime date;
}

/// The latest value of each measurement; [date] is the latest measurement day.
class ReportMeasurements {
  const ReportMeasurements({
    required this.date,
    this.weightKg,
    this.heightCm,
    this.imc,
    this.imcCategoria,
    this.indiceCormico,
    this.indiceEsquelico,
    this.alavanca,
    this.maturityOffset,
    this.ageAtPhv,
  });
  final DateTime date;
  final ReportValue? weightKg, heightCm, imc, indiceCormico, indiceEsquelico, alavanca, maturityOffset, ageAtPhv;
  final String? imcCategoria; // from the same measurement as [imc]
}

/// Which PDF: "Simples" (latest result of each test, with biometrics and attendance) or "Performance"
/// (every result of each test since the first, with "Gráficos de performance").
enum ReportKind {
  simple('Simples'),
  performance('Performance');

  const ReportKind(this.label);
  final String label;
}

/// One test's results within the period, already formatted ("0:40,8", "1,85 m"): the best, the latest,
/// and every result for the history and the chart.
class ReportTestBest {
  const ReportTestBest({
    required this.name,
    required this.best,
    required this.date,
    required this.results,
    DateTime? latestDate,
    this.points = const [],
    this.pointLabels = const [],
    this.latest = '',
    this.lowest = '',
    this.highest = '',
  }) : latestDate = latestDate ?? date;
  final String name, best;
  /// Day of the best result.
  final DateTime date;
  /// Day of the latest result.
  final DateTime latestDate;
  final int results;

  /// Every result within the period, oldest first: what its performance chart draws.
  final List<ReportValue> points;
  /// [points] formatted, in the same order.
  final List<String> pointLabels;

  /// The latest, lowest and highest of [points], formatted for the chart's labels.
  final String latest, lowest, highest;

  /// A chart needs two results at least.
  bool get hasChart => points.length > 1;
}

/// Attendance marks within the period.
class ReportAttendance {
  const ReportAttendance({required this.present, required this.absent, required this.excused, required this.race});
  final int present, absent, excused, race;
  int get marked => present + absent + excused + race;

  /// (presente + prova) / every mark, as on the "Assiduidade" tab; null with no marks.
  double? get rate => marked == 0 ? null : (present + race) / marked;
}

/// Everything the athlete report may show, and nothing else: no NIF, address, emails, phones or notes
/// (medical or otherwise) have a field here, so they cannot reach the PDF.
class AthleteReportData {
  const AthleteReportData({
    required this.clubName,
    required this.generatedOn,
    required this.firstName,
    required this.lastName,
    required this.periodLabel,
    required this.biometricsOnly,
    required this.minor,
    this.kind = ReportKind.simple,
    this.birthYear,
    this.groupName,
    this.escalao,
    this.measurements,
    this.tests = const [],
    this.attendance,
  });

  final String clubName;
  final DateTime generatedOn; // Lisbon date
  final String firstName, lastName;
  final int? birthYear;
  final String? groupName, escalao;
  /// "Época 2026" or "Últimos 12 meses (12/12/2025 a 11/12/2026)".
  final String periodLabel;
  /// "Só biometria": no tests and no attendance.
  final bool biometricsOnly;
  /// Under 18 (or birth date unknown): the report carries the minor warning.
  final bool minor;
  /// "Simples" or "Performance" (full test history and "Gráficos de performance").
  final ReportKind kind;
  final ReportMeasurements? measurements;
  final List<ReportTestBest> tests;
  final ReportAttendance? attendance;

  String get name => '$firstName $lastName'.trim();

  /// Every string the report carries; tests use it to prove nothing private got in.
  List<String> debugAllText() => [
        clubName, firstName, lastName, periodLabel, ?groupName, ?escalao, ?measurements?.imcCategoria,
        for (final t in tests) ...[t.name, t.best, t.latest, t.lowest, t.highest, ...t.pointLabels],
      ];

  bool get performance => kind == ReportKind.performance;

  /// The tests the performance report draws a chart for: those with two or more results.
  List<ReportTestBest> get chartTests => biometricsOnly || !performance ? const [] : [for (final t in tests) if (t.hasChart) t];

  /// "Relatório individual" or "Relatório de performance".
  String get title => performance ? 'Relatório de performance' : 'Relatório individual';
}

const minorWarning = 'Contém dados pessoais de um menor. Partilhe apenas com o atleta / encarregado.';

/// One section of the report, as both the PDF and the on-screen preview show it.
class ReportSection {
  const ReportSection(this.title, this.rows, {this.empty});
  final String title;
  final List<(String, String)> rows; // label, value
  final String? empty; // shown instead of the rows when there are none
}

String _dated(String text, DateTime date, DateTime header) =>
    date.year == header.year && date.month == header.month && date.day == header.day ? text : '$text (${ptDate(date)})';

/// Birth year · group · escalão, leaving out what is unknown ("2012 · Formação · Iniciados").
String reportSubtitle(AthleteReportData d) => [?d.birthYear?.toString(), ?d.groupName, ?d.escalao].join(' · ');

List<ReportSection> reportSections(AthleteReportData d) {
  final out = <ReportSection>[];
  final m = d.measurements;
  if (m == null) {
    out.add(const ReportSection('Dados biométricos', [], empty: 'Sem medições.'));
  } else {
    String v(ReportValue? x, String Function(double) f) => x == null ? '–' : _dated(f(x.value), x.date, m.date);
    String kg(double x) => '${ptDecimal(x)} kg';
    String cm(double x) => '${ptDecimal(x)} cm';
    String years(double x) => '${ptDecimal(x)} anos';
    String n(double x) => ptDecimal(x, x.abs() < 10 ? 2 : 1);
    out.add(ReportSection('Dados biométricos (${ptDate(m.date)})', [
      if (m.weightKg != null || m.heightCm != null) ('Peso / Altura', '${v(m.weightKg, kg)} / ${v(m.heightCm, cm)}'),
      if (m.imc != null)
        ('IMC', _dated('${ptDecimal(m.imc!.value)}${m.imcCategoria == null ? '' : ' · ${m.imcCategoria} (OMS)'}', m.imc!.date, m.date)),
      if (m.indiceCormico != null || m.indiceEsquelico != null)
        ('Í. córmico / esquélico', '${v(m.indiceCormico, ptDecimal)} / ${v(m.indiceEsquelico, ptDecimal)}'),
      if (m.alavanca != null) ('Alavanca', v(m.alavanca, n)),
      if (m.maturityOffset != null) ('Maturação (offset)', v(m.maturityOffset, years)),
      if (m.ageAtPhv != null) ('Idade no PHV (est.)', v(m.ageAtPhv, years)),
    ], empty: 'Sem medições.'));
  }
  if (d.biometricsOnly) return out;
  if (d.performance) {
    out.add(ReportSection(testHistoryTitle, [
      for (final t in d.tests) ...[
        (t.name, 'melhor ${t.best} (${ptDate(t.date)})'),
        for (var i = t.points.length - 1; i >= 0; i--) ('   ${ptDate(t.points[i].date)}', t.pointLabels[i]),
      ],
    ], empty: 'Sem resultados de testes.'));
    return out; // the performance report is about tests: no attendance
  }
  out.add(ReportSection('Testes', [for (final t in d.tests) (t.name, 'último ${t.latest} (${ptDate(t.latestDate)})')],
      empty: 'Sem testes no período.'));
  final a = d.attendance;
  final rate = a?.rate;
  out.add(ReportSection(
    'Assiduidade',
    [
      if (a != null && rate != null) ...[
        ('${(rate * 100).round()}% de presença', '${a.race} ${a.race == 1 ? 'prova' : 'provas'} · ${a.marked} ${a.marked == 1 ? 'treino marcado' : 'treinos marcados'}'),
        ('Presente ${a.present} · Falta ${a.absent} · Justificada ${a.excused} · Prova ${a.race}', ''),
      ],
    ],
    empty: 'Sem registos de presença no período.',
  ));
  return out;
}

/// The built-in PDF fonts (Helvetica) write latin-1 through WinAnsiEncoding, which covers Portuguese
/// (ã, ç, é, º, ·); anything else is mapped to a close latin-1 character, or "?", instead of failing.
String pdfSafe(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r <= 0xff) {
      b.writeCharCode(r);
      continue;
    }
    b.write(switch (r) {
      0x2018 || 0x2019 || 0x201a || 0x2032 => "'",
      0x201c || 0x201d || 0x201e || 0x2033 => '"',
      0x2010 || 0x2011 || 0x2012 || 0x2013 || 0x2014 || 0x2212 => '-',
      0x2026 => '...',
      0x2022 => '·',
      0x00a0 || 0x202f || 0x2009 => ' ',
      _ => '?',
    });
  }
  return b.toString();
}

const _ink = PdfColor.fromInt(0xFF1C2417);
const _mid = PdfColor.fromInt(0xFF6B7466);
const _line = PdfColor.fromInt(0xFFE1E5DC);
const _deep = PdfColor.fromInt(0xFF2F4A12);
const _warn = PdfColor.fromInt(0xFFFDF3DC);
const _accent = PdfColor.fromInt(0xFF5E8C1F);

const performanceChartsTitle = 'Gráficos de performance';
const testHistoryTitle = 'Histórico de testes';

/// Where each point of a chart goes in a [width] × [height] box whose origin is the bottom-left corner (as PDF
/// draws): dates spaced by time, values between the lowest (bottom) and highest (top), with [pad] around.
List<(double, double)> chartLayout(List<ReportValue> points, double width, double height, {double pad = 6}) {
  if (points.isEmpty) return const [];
  final w = width - 2 * pad, h = height - 2 * pad;
  final t0 = points.first.date.millisecondsSinceEpoch.toDouble(), t1 = points.last.date.millisecondsSinceEpoch.toDouble();
  var lo = points.map((p) => p.value).reduce((a, b) => a < b ? a : b);
  var hi = points.map((p) => p.value).reduce((a, b) => a > b ? a : b);
  if (hi - lo < 1e-9) {
    lo -= 1;
    hi += 1;
  }
  return [
    for (final p in points)
      (
        t1 == t0 ? width / 2 : pad + (p.date.millisecondsSinceEpoch - t0) / (t1 - t0) * w,
        pad + (p.value - lo) / (hi - lo) * h,
      ),
  ];
}

/// The athlete report as an A4 PDF. [compress] is turned off in tests to search the text.
Future<Uint8List> buildAthleteReport(AthleteReportData d, {bool compress = true}) async {
  pw.Widget text(String s, {double size = 10, bool bold = false, PdfColor color = _ink}) =>
      pw.Text(pdfSafe(s), style: pw.TextStyle(fontSize: size, color: color, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal));

  pw.Widget section(ReportSection s) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 14),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          text(s.title, size: 12, bold: true, color: _deep),
          pw.Divider(color: _line, height: 8),
          if (s.rows.isEmpty && s.empty != null) text(s.empty!, color: _mid),
          for (final (label, value) in s.rows)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: value.isEmpty
                  ? text(label, color: _mid)
                  : pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.SizedBox(width: 170, child: text(label, color: _mid)),
                      pw.Expanded(child: text(value, bold: true)),
                    ]),
            ),
        ]),
      );

  const chartW = 445.0, chartH = 90.0;
  pw.Widget chart(ReportTestBest t) {
    final pts = chartLayout(t.points, chartW, chartH);
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(children: [
          pw.Expanded(child: text(t.name, bold: true)),
          text('último ${t.latest} · melhor ${t.best}', size: 9, color: _mid),
        ]),
        pw.SizedBox(height: 4),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(
            width: 70,
            height: chartH,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: t.lowest == t.highest ? pw.MainAxisAlignment.center : pw.MainAxisAlignment.spaceBetween,
              children: [
                // Bigger values are higher up, whichever way is better.
                text(t.highest, size: 8, color: _mid),
                if (t.lowest != t.highest) text(t.lowest, size: 8, color: _mid),
              ],
            ),
          ),
          pw.SizedBox(width: 6),
          pw.CustomPaint(
            size: const PdfPoint(chartW, chartH),
            painter: (canvas, size) {
              canvas
                ..setStrokeColor(_line)
                ..setLineWidth(0.8)
                ..moveTo(0, 0.4)
                ..lineTo(size.x, 0.4)
                ..moveTo(0, size.y - 0.4)
                ..lineTo(size.x, size.y - 0.4)
                ..strokePath();
              canvas
                ..setStrokeColor(_accent)
                ..setLineWidth(1.6)
                ..setLineJoin(PdfLineJoin.round);
              for (var i = 0; i < pts.length; i++) {
                i == 0 ? canvas.moveTo(pts[i].$1, pts[i].$2) : canvas.lineTo(pts[i].$1, pts[i].$2);
              }
              canvas.strokePath();
              canvas.setFillColor(_accent);
              for (final (x, y) in pts) {
                canvas.drawEllipse(x, y, 2.4, 2.4);
              }
              canvas.fillPath();
              final (lx, ly) = pts.last;
              canvas
                ..drawEllipse(lx, ly, 3.6, 3.6)
                ..fillPath();
            },
          ),
        ]),
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 76, top: 2),
          child: pw.SizedBox(
            width: chartW,
            child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              text(ptDate(t.points.first.date), size: 8, color: _mid),
              text('${t.points.length} resultados', size: 8, color: _mid),
              text(ptDate(t.points.last.date), size: 8, color: _mid),
            ]),
          ),
        ),
      ]),
    );
  }

  final charts = d.chartTests;
  final doc = pw.Document(compress: compress, title: pdfSafe('${d.title} · ${d.name}'), creator: 'Gestor de Atletas');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    footer: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      if (d.minor)
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(6),
          color: _warn,
          child: text(minorWarning, size: 9),
        ),
      pw.SizedBox(height: 4),
      pw.Row(children: [
        pw.Expanded(child: text('Gestor de Atletas', size: 8, color: _mid)),
        text('${ctx.pageNumber}/${ctx.pagesCount}', size: 8, color: _mid),
      ]),
    ]),
    build: (ctx) => [
      text(d.clubName, size: 16, bold: true, color: _deep),
      text('${d.title} · ${ptDate(d.generatedOn)}', color: _mid),
      pw.SizedBox(height: 14),
      text(d.name, size: 18, bold: true),
      if (reportSubtitle(d).isNotEmpty) text(reportSubtitle(d), size: 11, color: _mid),
      if (!d.biometricsOnly) text('Período: ${d.periodLabel}', size: 10, color: _mid),
      for (final s in reportSections(d)) ...[
        section(s),
        if (s.title == testHistoryTitle && charts.isNotEmpty) ...[
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 14),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              text(performanceChartsTitle, size: 12, bold: true, color: _deep),
              pw.Divider(color: _line, height: 8),
            ]),
          ),
          for (final t in charts) chart(t),
        ],
      ],
    ],
  ));
  return doc.save();
}

/// "relatorio-joao-goncalves-11-12-2026.pdf" ("performance-…" for [ReportKind.performance]): first word of the
/// first name, last word of the last name, ASCII only.
String reportFilename(String firstName, String lastName, DateTime date, {ReportKind kind = ReportKind.simple}) {
  String slug(String s) => foldAccents(s).replaceAll(RegExp('[^a-z0-9]'), '');
  final firsts = firstName.trim().split(RegExp(r'\s+')), lasts = lastName.trim().split(RegExp(r'\s+'));
  final parts = [slug(firsts.first), slug(lasts.last)].where((p) => p.isNotEmpty).toList();
  final who = parts.isEmpty ? 'atleta' : parts.join('-');
  final dd = date.day.toString().padLeft(2, '0'), mm = date.month.toString().padLeft(2, '0');
  return '${kind == ReportKind.performance ? 'performance' : 'relatorio'}-$who-$dd-$mm-${date.year}.pdf';
}
