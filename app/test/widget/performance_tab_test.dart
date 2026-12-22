import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/ui/screens/atleta/performance_tab.dart';
import 'package:gestor_atletas/ui/widgets/evolution_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../fakes/fake_tests_source.dart';

final client = SupabaseClient('http://localhost:54321', 'test-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

FakeTestsSource sample() {
  final swim = testRow('t1', '50 m livres', unit: 'time', better: 'lower');
  final jump = testRow('t2', 'Salto', segment: 'outro', unit: 'distance', better: 'higher');
  return FakeTestsSource()
    ..results = [
      result('t1', '2026-10-01', 42.0, swim),
      result('t1', '2026-11-01', 40.8, swim),
      result('t2', '2026-10-01', 3.1, jump),
      result('t2', '2026-11-01', 2.9, jump),
    ]
    ..bests = [
      best('a1', 't1', 40.8, 40.8),
      best('a1', 't2', 2.9, 3.1, bestDate: '2026-10-01'),
    ]
    ..assessmentRows = [
      {'id': 'x1', 'date': '2026-09-01', 'segment': 'natacao', 'score': 2, 'comment': null},
      {'id': 'x2', 'date': '2026-12-01', 'segment': 'natacao', 'score': 3, 'comment': 'Boa evolução'},
    ];
}

Future<void> open(WidgetTester t, FakeTestsSource src) async {
  await t.binding.setSurfaceSize(const Size(400, 1600));
  await t.pumpWidget(MaterialApp(home: Scaffold(body: PerformanceTab(athleteId: 'a1', name: 'João', client: client, repo: TestsRepository(src)))));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('"Gráficos de performance": one chart per test with two or more results, latest labelled', (t) async {
    final src = sample();
    final run = testRow('t3', '1000 m', segment: 'corrida', unit: 'time', better: 'lower');
    src.results.add(result('t3', '2026-11-01', 242.0, run));
    src.bests.add(best('a1', 't3', 242.0, 242.0));
    await open(t, src);
    expect(find.text('Gráficos de performance'), findsOneWidget);
    expect(find.text('Exportar PDF'), findsOneWidget);
    final swim = find.byKey(const Key('chart-t1'));
    expect(swim, findsOneWidget);
    expect(find.byKey(const Key('chart-t2')), findsOneWidget);
    expect(find.byKey(const Key('chart-t3')), findsNothing, reason: 'one result is not a chart');
    expect(find.descendant(of: swim, matching: find.text('01/10/2026 a 01/11/2026 · 2 resultados · menor é melhor')), findsOneWidget);
    expect(find.descendant(of: swim, matching: find.text('Melhor 0:40,8 (01/11/2026)')), findsOneWidget);
    final chart = t.widget<EvolutionChart>(find.descendant(of: swim, matching: find.byType(EvolutionChart)));
    expect([for (final p in chart.points) p.value], [42.0, 40.8], reason: 'oldest first');
    expect(chart.latestLabel, '0:40,8');
  });

  testWidgets('no chart when no test has two results, the export is still there', (t) async {
    final src = FakeTestsSource()
      ..results = [result('t1', '2026-10-01', 42.0, testRow('t1', '50 m livres', unit: 'time', better: 'lower'))]
      ..bests = [best('a1', 't1', 42.0, 42.0)];
    await open(t, src);
    expect(find.byType(EvolutionChart), findsNothing);
    expect(find.text('Sem gráficos: cada teste precisa de pelo menos dois resultados.'), findsOneWidget);
    expect(find.byKey(const Key('export-pdf')), findsOneWidget);
  });

}
