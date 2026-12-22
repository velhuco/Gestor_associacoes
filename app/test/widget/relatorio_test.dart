import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/report/report_loader.dart';
import 'package:gestor_atletas/ui/screens/relatorio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/report_fixture.dart';

// Unused by the screen when a loader is injected; built outside the fake-async test zone so its timers do not leak.
late final SupabaseClient client;

class _Out {
  final calls = <(Uint8List, String)>[];
  Future<void> call(Uint8List bytes, String filename) async => calls.add((bytes, filename));
}

void main() {
  setUpAll(() => client = SupabaseClient('https://example.test', 'publishable-test'));
  tearDownAll(() => client.dispose());

  Future<(ReportFixture, _Out, _Out)> open(WidgetTester t, {ReportLoader? loader}) async {
    final f = ReportFixture();
    final share = _Out(), save = _Out();
    await t.binding.setSurfaceSize(const Size(400, 2000));
    await t.pumpWidget(MaterialApp(
      home: RelatorioScreen(
        athleteId: 'a1',
        name: 'João Conceição',
        client: client,
        loader: loader ?? f.loader(),
        clubName: 'Triatlo Viseu',
        share: share.call,
        save: save.call,
      ),
    ));
    await t.pumpAndSettle();
    return (f, share, save);
  }

  testWidgets('previews the season report, with the minor warning and the privacy note', (t) async {
    final (f, _, _) = await open(t);
    expect(find.text('Triatlo Viseu'), findsOneWidget);
    expect(find.text('Relatório individual · 11/12/2026'), findsOneWidget);
    expect(find.text('João Conceição'), findsOneWidget);
    expect(find.text('2012 · Formação Avançada · Iniciados'), findsOneWidget);
    expect(find.text('Dados biométricos (01/12/2026)'), findsOneWidget);
    expect(find.text('42,5 kg / 152,0 cm'), findsOneWidget);
    expect(find.text('último 0:40,8 (02/11/2026)'), findsOneWidget);
    expect(find.text('83% de presença'), findsOneWidget);
    expect(find.text('Gráficos de performance'), findsNothing);
    expect(find.text('Contém dados pessoais de um menor. Partilhe apenas com o atleta / encarregado.'), findsOneWidget);
    expect(find.text('Sem dados privados (NIF, morada, emails) nem notas médicas no relatório.'), findsOneWidget);
    expect(f.athletes.privateReads, 0);
    expect(f.athletes.medicalReads, isEmpty);
    for (final s in secrets) {
      expect(find.textContaining(s), findsNothing);
    }
  });

  testWidgets('period and content selectors change the preview', (t) async {
    await open(t);
    expect(find.text('Época 2026'), findsOneWidget);
    await t.tap(find.text('Últimos 12 meses'));
    await t.pumpAndSettle();
    expect(find.text('último 0:40,8 (02/11/2026)'), findsOneWidget);
    expect(find.text('63% de presença'), findsOneWidget);

    await t.tap(find.text('Só biometria'));
    await t.pumpAndSettle();
    expect(find.text('Dados biométricos (01/12/2026)'), findsOneWidget);
    expect(find.text('Testes'), findsNothing);
    expect(find.text('Assiduidade'), findsNothing);
    expect(find.textContaining('presença'), findsNothing);
  });

  testWidgets('"Performance" shows the full history and the charts, and exports performance-….pdf', (t) async {
    final (_, share, _) = await open(t);
    await t.tap(find.text('Performance'));
    await t.pumpAndSettle();
    expect(find.text('Relatório de performance · 11/12/2026'), findsOneWidget);
    expect(find.text('Período'), findsNothing, reason: 'the full history has no period');
    expect(find.text('Só biometria'), findsNothing);
    expect(find.text('Histórico de testes'), findsOneWidget);
    expect(find.text('melhor 0:39,5 (20/12/2025)'), findsOneWidget);
    expect(find.text('0:41,9'), findsOneWidget);
    expect(find.text('Gráficos de performance'), findsOneWidget);
    expect(find.byKey(const Key('report-chart-50 m livres')), findsOneWidget);
    expect(find.byKey(const Key('report-chart-1000 m')), findsNothing, reason: 'one result is not a chart');
    expect(find.text('Assiduidade'), findsNothing);

    await t.runAsync(() async {
      await t.tap(find.text('Partilhar PDF'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pumpAndSettle();
    expect(share.calls.single.$2, 'performance-joao-conceicao-11-12-2026.pdf');

    await t.tap(find.text('Simples'));
    await t.pumpAndSettle();
    expect(find.text('Gráficos de performance'), findsNothing);
    expect(find.text('Período'), findsOneWidget);
  });

  testWidgets('"Partilhar PDF" and "Guardar" hand over the PDF with an ASCII file name', (t) async {
    final (_, share, save) = await open(t);
    await t.runAsync(() async {
      await t.tap(find.text('Partilhar PDF'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pumpAndSettle();
    expect(share.calls, hasLength(1));
    expect(latin1.decode(share.calls.single.$1.sublist(0, 5)), '%PDF-');
    expect(share.calls.single.$2, 'relatorio-joao-conceicao-11-12-2026.pdf');

    await t.runAsync(() async {
      await t.tap(find.text('Guardar'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pumpAndSettle();
    expect(save.calls.single.$2, 'relatorio-joao-conceicao-11-12-2026.pdf');
  });

  testWidgets('a failed load offers to try again', (t) async {
    final f = ReportFixture();
    final failing = ReportLoader(report: _Failing(), athletes: f.athletes, measurements: f.measurements, tests: f.tests, nowUtc: ReportFixture.now);
    await open(t, loader: failing);
    expect(find.text('Não foi possível preparar o relatório.'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsOneWidget);
    expect(find.text('Partilhar PDF'), findsNothing);
  });
}

class _Failing implements ReportSource {
  @override
  Future<Map<String, dynamic>?> athlete(String id) async => throw Exception('offline');
  @override
  Future<String?> escalao(DateTime dob, int refYear) async => null;
}
