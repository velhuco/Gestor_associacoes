import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/ui/screens/testes_lote.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_tests_source.dart';

void main() {
  late FakeTestsSource src;
  late TestsRepository repo;

  setUp(() {
    src = FakeTestsSource()
      ..testsById = {'t1': testRow('t1', '50 m livres', unit: 'time', better: 'lower')}
      ..members = {
        'g1': [athlete('a1', 'Ana', 'Silva'), athlete('a2', 'Bruno', 'Costa'), athlete('a3', 'Carla', 'Dias')],
      }
      ..bests = [best('a1', 't1', 41.0, 40.8), best('a2', 't1', 44.1, 44.1)];
    repo = TestsRepository(src, nowUtc: () => DateTime.utc(2026, 12, 11, 10));
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: TestesLoteScreen(repo: repo)));
    await tester.pumpAndSettle();
  }

  Finder cell(String id) => find.byKey(ValueKey('value-$id'));
  FilledButton saveButton(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const ValueKey('guardar')));

  testWidgets('lists the group with each best, today\'s date and the format line', (tester) async {
    await open(tester);
    expect(find.text('Ana Silva'), findsOneWidget);
    expect(find.text('melhor 0:40,8'), findsOneWidget);
    expect(find.text('Carla Dias'), findsOneWidget);
    expect(find.text('sem resultados'), findsOneWidget);
    expect(find.text('11/12/2026'), findsOneWidget);
    expect(find.textContaining('menor é melhor'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('an invalid cell shows the format and disables Guardar', (tester) async {
    await open(tester);
    await tester.enterText(cell('a1'), '0:39,5');
    await tester.enterText(cell('a2'), '1.05.3');
    await tester.pump();
    expect(find.text('Formato: m:ss,d'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('a value better than the best shows Recorde pessoal; a worse one does not', (tester) async {
    await open(tester);
    await tester.enterText(cell('a1'), '39,5');
    await tester.enterText(cell('a2'), '0:45');
    await tester.enterText(cell('a3'), '50');
    await tester.pump();
    expect(find.text('Recorde pessoal'), findsOneWidget);
  });

  testWidgets('Guardar counts the filled cells, saves them and clears the sheet', (tester) async {
    await open(tester);
    await tester.enterText(cell('a1'), '0:39,5');
    await tester.enterText(cell('a3'), '1:05,3');
    await tester.pump();
    expect(find.text('Guardar 2 resultados'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guardar')));
    await tester.pumpAndSettle();
    expect(src.resultsSaved, [
      {'test_id': 't1', 'athlete_id': 'a1', 'date': '2026-12-11', 'value': 39.5},
      {'test_id': 't1', 'athlete_id': 'a3', 'date': '2026-12-11', 'value': 65.3},
    ]);
    expect(find.text('2 resultados guardados'), findsOneWidget);
    expect(tester.widget<TextField>(cell('a1')).controller!.text, isEmpty);
  });

  testWidgets('a failed save keeps the values on screen', (tester) async {
    src.failInsertResults = Exception('offline');
    await open(tester);
    await tester.enterText(cell('a1'), '0:39,5');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('guardar')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível guardar'), findsOneWidget);
    expect(tester.widget<TextField>(cell('a1')).controller!.text, '0:39,5');
  });

  testWidgets('Criar teste adds a test to the catalogue', (tester) async {
    await open(tester);
    await tester.tap(find.text('Criar teste…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('novo-nome')), 'Salto horizontal');
    await tester.tap(find.text('Distância (m)'));
    await tester.tap(find.text('Maior'));
    await tester.pump();
    await tester.tap(find.text('Criar'));
    await tester.pumpAndSettle();
    expect(src.testsCreated.single, containsPair('name', 'Salto horizontal'));
    expect(src.testsCreated.single, containsPair('unit', 'distance'));
    expect(src.testsCreated.single, containsPair('better', 'higher'));
    expect(find.textContaining('Salto horizontal'), findsOneWidget);
    expect(find.textContaining('maior é melhor'), findsOneWidget);
  });
}
