import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/ui/screens/comparacao_grupo.dart';

import '../fakes/fake_tests_source.dart';

Future<FakeTestsSource> open(WidgetTester t, {required String better, required String unit}) async {
  final src = FakeTestsSource()
    ..testsById['t1'] = testRow('t1', 'Teste', unit: unit, better: better)
    ..members['g1'] = [
      athlete('a1', 'Maria do Carmo', 'Albuquerque Figueiredo'),
      athlete('a2', 'Ana', 'Costa'),
      athlete('a3', 'Rui', 'Sá'),
      athlete('a4', 'Bea', 'Lima'),
    ]
    ..members['g2'] = [athlete('b1', 'Duarte', 'Pires')]
    ..bests = [best('a1', 't1', 42.0, 40.8), best('a3', 't1', 39.9, 39.9), best('a4', 't1', 45.1, 44.0)];
  final repo = TestsRepository(src);
  await t.binding.setSurfaceSize(const Size(400, 1000));
  await t.pumpWidget(MaterialApp(home: ComparacaoGrupoScreen(repo: repo, test: await repo.test('t1'), groupId: 'g1')));
  await t.pumpAndSettle();
  return src;
}

List<String> order(WidgetTester t) {
  final rows = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('row-')).evaluate().toList()
    ..sort((a, b) => t.getTopLeft(find.byWidget(a.widget)).dy.compareTo(t.getTopLeft(find.byWidget(b.widget)).dy));
  return [for (final e in rows) (e.widget.key! as ValueKey<String>).value.substring(4)];
}

void main() {
  testWidgets('lower is better: ascending by best, without a result last', (t) async {
    await open(t, better: 'lower', unit: 'time');
    expect(order(t), ['a3', 'a1', 'a4', 'a2']);
    expect(find.text('Melhor 0:39,9'), findsOneWidget);
    expect(find.text('Último 0:42,0'), findsNothing); // whole tenth shown without ",0"
    expect(find.text('Último 0:42'), findsOneWidget);
    expect(find.text('Sem resultados'), findsOneWidget);
    expect(find.text('1.º'), findsOneWidget);
    expect(find.text('Maria do Carmo Albuquerque Figueiredo'), findsOneWidget);
  });

  testWidgets('higher is better: descending by best, without a result last', (t) async {
    await open(t, better: 'higher', unit: 'distance');
    expect(order(t), ['a4', 'a1', 'a3', 'a2']);
    expect(find.text('Melhor 44 m'), findsOneWidget);
    expect(find.text('maior é melhor'), findsOneWidget);
  });

  testWidgets('another group can be picked', (t) async {
    await open(t, better: 'lower', unit: 'time');
    await t.tap(find.byKey(const Key('group-picker')));
    await t.pumpAndSettle();
    await t.tap(find.text('Iniciação 1').last);
    await t.pumpAndSettle();
    expect(order(t), ['b1']);
  });
}
