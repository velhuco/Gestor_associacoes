import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/ui/screens/atleta/testes_tab.dart';
import 'package:gestor_atletas/ui/screens/comparacao_grupo.dart';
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
  await t.pumpWidget(MaterialApp(home: Scaffold(body: TestesTab(athleteId: 'a1', client: client, repo: TestsRepository(src)))));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('latest and best per test, "Recorde pessoal" only when the latest is the best', (t) async {
    await open(t, sample());
    expect(find.descendant(of: find.byKey(const Key('test-t1')), matching: find.text('50 m livres')), findsOneWidget);
    expect(find.text('Último 0:40,8 · 01/11/2026'), findsOneWidget);
    expect(find.text('Melhor 0:40,8'), findsOneWidget);
    expect(find.text('Último 2,9 m · 01/11/2026'), findsOneWidget);
    expect(find.text('Melhor 3,1 m'), findsOneWidget);
    expect(find.text('Recorde pessoal'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('test-t1')), matching: find.text('Recorde pessoal')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('test-t2')), matching: find.text('Recorde pessoal')), findsNothing);
  });

  testWidgets('no charts here: they are on the Performance tab', (t) async {
    await open(t, sample());
    expect(find.text('Gráficos de performance'), findsNothing);
    expect(find.byType(EvolutionChart), findsNothing);
  });

  testWidgets('assessments: latest per segment, and only scores 1 to 5 can be given', (t) async {
    final src = sample();
    await open(t, src);
    expect(find.byKey(const Key('assess-natacao')), findsOneWidget);
    expect(find.text('3/5 · 01/12/2026'), findsOneWidget);
    expect(find.text('Boa evolução'), findsOneWidget);

    await t.tap(find.text('+ Avaliação'));
    await t.pumpAndSettle();
    for (var s = 1; s <= 5; s++) {
      expect(find.byKey(Key('score-$s')), findsOneWidget);
    }
    expect(find.byKey(const Key('score-0')), findsNothing);
    expect(find.byKey(const Key('score-6')), findsNothing);
    FilledButton save() => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Guardar'));
    expect(save().onPressed, isNull); // nothing picked yet
    await t.tap(find.byKey(const Key('segment-corrida')));
    await t.pump();
    expect(save().onPressed, isNull); // still no score
    await t.tap(find.byKey(const Key('score-4')));
    await t.enterText(find.byKey(const Key('assess-comment')), 'Ritmo mais regular');
    await t.pump();
    expect(save().onPressed, isNotNull);
    await t.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await t.pumpAndSettle();
    expect(src.assessmentsSaved.single, containsPair('score', 4));
    expect(src.assessmentsSaved.single, containsPair('segment', 'corrida'));
    expect(src.assessmentsSaved.single, containsPair('comment', 'Ritmo mais regular'));
    expect(find.text('Avaliação guardada'), findsOneWidget);
    expect(find.text('Ritmo mais regular'), findsOneWidget); // reloaded
  });

  testWidgets('opens the group comparison for a test, on the athlete\'s group', (t) async {
    final src = sample()
      ..testsById['t1'] = testRow('t1', '50 m livres', unit: 'time', better: 'lower')
      ..members['g1'] = [athlete('a1', 'Ana', 'Costa')];
    await open(t, src);
    await t.tap(find.descendant(of: find.byKey(const Key('test-t1')), matching: find.text('Comparar no grupo')));
    await t.pumpAndSettle();
    expect(find.byType(ComparacaoGrupoScreen), findsOneWidget);
    expect(find.text('Ana Costa'), findsOneWidget);
  });

  testWidgets('no results yet', (t) async {
    await open(t, FakeTestsSource());
    expect(find.text('Sem resultados de testes.'), findsOneWidget);
    expect(find.text('Sem avaliações.'), findsOneWidget);
  });
}
