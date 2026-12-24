import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/report/athlete_report.dart';
import 'package:gestor_atletas/report/report_loader.dart';

import '../support/pdf_text.dart';
import '../support/report_fixture.dart';

void main() {
  Future<AthleteReportData> load({
    ReportPeriod period = ReportPeriod.season,
    bool biometricsOnly = false,
    ReportKind kind = ReportKind.simple,
    ReportFixture? f,
  }) async {
    final fx = f ?? ReportFixture();
    final loader = fx.loader();
    final inputs = await loader.fetch('a1');
    return composeReport(inputs, clubName: 'Triatlo Viseu', today: loader.today, period: period, biometricsOnly: biometricsOnly, kind: kind);
  }

  group('PDF', () {
    test('shows name, group, latest measurements, latest results and attendance %, and nothing private', () async {
      final f = ReportFixture();
      final bytes = await buildAthleteReport(await load(f: f), compress: false);
      expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
      final text = pdfText(bytes);

      // header and identity, accents included (latin-1 / WinAnsi in Helvetica)
      expect(text, contains('Triatlo Viseu'));
      expect(text, contains('Relatório individual · 11/12/2026'));
      expect(text, contains('João Conceição'));
      expect(text, contains('2012 · Formação Avançada · Iniciados'));
      expect(text, contains('Época 2026'));
      // latest measurements, with their date
      expect(text, contains('Dados biométricos (01/12/2026)'));
      expect(text, contains('42,5 kg'));
      expect(text, contains('152,0 cm'));
      expect(text, contains('18,4 · Normal (OMS)'));
      expect(text, contains('51,6 / 93,6'));
      expect(text, contains('14,1 anos'));
      // "Simples": the latest result of each test within the season, no history and no charts
      expect(text, contains('50 m livres último 0:40,8 (02/11/2026)'));
      expect(text, contains('1000 m último 4:02 (10/10/2026)'));
      expect(text, isNot(contains('0:41,9')));
      expect(text, isNot(contains('Salto horizontal')));
      expect(text, isNot(contains('Gráficos de performance')));
      // attendance in the season: 4 present + 1 race of 6 marks
      expect(text, contains('83% de presença'));
      expect(text, contains('1 prova'));
      // the minor warning travels with the document
      expect(text, contains('Contém dados pessoais de um menor. Partilhe apenas com o atleta / encarregado.'));

      final raw = latin1.decode(bytes);
      for (final s in secrets) {
        expect(text, isNot(contains(s)), reason: '"$s" must not be in the report text');
        expect(raw, isNot(contains(s)), reason: '"$s" must not be anywhere in the PDF');
      }
    });

    test('last 12 months picks the results and marks of that window', () async {
      final text = pdfText(await buildAthleteReport(await load(period: ReportPeriod.last12Months), compress: false));
      expect(text, contains('Últimos 12 meses (12/12/2025 a 11/12/2026)'));
      expect(text, contains('50 m livres último 0:40,8 (02/11/2026)'));
      expect(text, contains('63% de presença'));
      expect(text, isNot(contains('Salto horizontal')));
    });

    test('"Performance": full history of every test, charts for those with two results or more, no attendance', () async {
      final f = ReportFixture();
      final d = await load(f: f, kind: ReportKind.performance);
      expect([for (final t in d.chartTests) t.name], ['50 m livres'], reason: 'the only test with more than one result');
      final bytes = await buildAthleteReport(d, compress: false);
      final text = pdfText(bytes);
      expect(text, contains('Relatório de performance · 11/12/2026'));
      expect(text, contains('Período: Histórico completo'));
      expect(text, contains('Dados biométricos (01/12/2026)'));
      expect(text, contains('Histórico de testes'));
      // every result, newest first, before the season too, under each test's best
      expect(text, contains('50 m livres melhor 0:39,5 (20/12/2025) 02/11/2026 0:40,8 02/05/2026 0:41,9 20/12/2025 0:39,5'));
      expect(text, contains('Salto horizontal melhor 1,8 m (01/03/2025) 01/03/2025 1,8 m'));
      // the chart: title, value range and dates
      expect(text, contains('Gráficos de performance'));
      expect(text, contains('último 0:40,8 · melhor 0:39,5'));
      expect(text, contains('0:41,9 0:39,5'));
      expect(text, contains('20/12/2025 3 resultados 02/11/2026'));
      expect(text, isNot(contains('Assiduidade')));
      expect(text, isNot(contains('presença')));
      final raw = latin1.decode(bytes);
      for (final s in secrets) {
        expect(raw, isNot(contains(s)), reason: '"$s" must not be anywhere in the PDF');
      }
      expect(d.debugAllText().join('\n'), allOf([for (final s in secrets) isNot(contains(s))]));
    });

    test('chartLayout spaces points by date and puts bigger values higher', () {
      final pts = chartLayout([
        ReportValue(10, DateTime(2026, 1, 1)),
        ReportValue(20, DateTime(2026, 1, 2)),
        ReportValue(15, DateTime(2026, 1, 5)),
      ], 112, 52);
      expect(pts[0], (6.0, 6.0));
      expect(pts[1], (31.0, 46.0));
      expect(pts[2], (106.0, 26.0));
      expect(chartLayout([ReportValue(3, DateTime(2026, 1, 1))], 100, 50), [(50.0, 25.0)]);
    });

    test('"Só biometria" leaves out tests and attendance', () async {
      final text = pdfText(await buildAthleteReport(await load(biometricsOnly: true), compress: false));
      expect(text, contains('Dados biométricos (01/12/2026)'));
      expect(text, isNot(contains('Testes')));
      expect(text, isNot(contains('50 m livres')));
      expect(text, isNot(contains('Assiduidade')));
      expect(text, isNot(contains('presença')));
    });

    test('compressed by default, and characters outside latin-1 do not break it', () async {
      final d = AthleteReportData(
        clubName: 'Clube “Ação” — Viseu',
        generatedOn: DateTime(2026, 12, 11),
        firstName: 'Zoë',
        lastName: 'Łukasz 🏊',
        periodLabel: 'Época 2026',
        biometricsOnly: false,
        minor: false,
        measurements: ReportMeasurements(date: DateTime(2026, 12, 1), maturityOffset: ReportValue(-1.2, DateTime(2026, 12, 1))),
      );
      final packed = await buildAthleteReport(d);
      expect(latin1.decode(packed.sublist(0, 5)), '%PDF-');
      final text = pdfText(await buildAthleteReport(d, compress: false));
      expect(text, contains('Clube "Ação" - Viseu'));
      expect(text, contains('Zoë ?ukasz ?'));
      expect(text, isNot(contains('Contém dados pessoais de um menor')));
      expect(text, contains('Sem testes no período.'));
      expect(text, contains('-1,2 anos'));
    });
  });

  group('loader', () {
    test('never reads athlete_private nor medical notes, and keeps no private field', () async {
      final f = ReportFixture();
      final d = await load(f: f);
      expect(f.athletes.privateReads, 0);
      expect(f.athletes.medicalReads, isEmpty);
      expect(d.firstName, 'João');
      expect(d.lastName, 'Conceição');
      expect(d.birthYear, 2012);
      expect(d.groupName, 'Formação Avançada');
      expect(d.escalao, 'Iniciados');
      expect(f.report.escalaoAsked, [(DateTime(2012, 3, 4), 2026)]);
      expect(d.minor, isTrue);
      expect(d.debugAllText().join('\n'), allOf([for (final s in secrets) isNot(contains(s))]));
    });

    test('latest value of each measurement, dated when older than the latest measurement', () async {
      final f = ReportFixture();
      f.measurements.rows.add({'id': 'm3', 'date': '2026-12-05', 'weight_kg': 43.0, 'notes': null});
      final m = (await load(f: f)).measurements!;
      expect(m.date, DateTime(2026, 12, 5));
      expect(m.weightKg!.value, 43.0);
      expect(m.heightCm!.value, 152.0);
      expect(m.heightCm!.date, DateTime(2026, 12, 1));
      final text = pdfText(await buildAthleteReport(await load(f: f), compress: false));
      expect(text, contains('Dados biométricos (05/12/2026)'));
      expect(text, contains('43,0 kg / 152,0 cm (01/12/2026)'));
    });

    test('an adult is not flagged as a minor; no birth date is treated as a minor', () async {
      final adult = ReportFixture();
      adult.report.row['date_of_birth'] = '1990-01-01';
      expect((await load(f: adult)).minor, isFalse);
      final unknown = ReportFixture();
      unknown.report.row['date_of_birth'] = null;
      final d = await load(f: unknown);
      expect(d.minor, isTrue);
      expect(d.birthYear, isNull);
      expect(d.escalao, isNull);
    });

    test('no marks in the period', () async {
      final f = ReportFixture();
      f.athletes.attendanceRows.clear();
      final d = await load(f: f);
      expect(d.attendance!.marked, 0);
      expect(d.attendance!.rate, isNull);
      expect(pdfText(await buildAthleteReport(d, compress: false)), contains('Sem registos de presença no período.'));
    });
  });

  test('file name is ASCII: relatorio-<first>-<last>-<dd-mm-aaaa>.pdf', () {
    expect(reportFilename('João Maria', 'da Conceição Gonçalves', DateTime(2026, 12, 11)), 'relatorio-joao-goncalves-11-12-2026.pdf');
    expect(reportFilename('Zoë', "O'Neill", DateTime(2027, 1, 5)), 'relatorio-zoe-oneill-05-01-2027.pdf');
    expect(reportFilename('', '', DateTime(2027, 1, 5)), 'relatorio-atleta-05-01-2027.pdf');
    expect(reportFilename('João', 'Conceição', DateTime(2027, 1, 5), kind: ReportKind.performance), 'performance-joao-conceicao-05-01-2027.pdf');
  });
}
