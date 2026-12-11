import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/measurements_repository.dart';
import 'package:gestor_atletas/ui/screens/atleta/biometricos_tab.dart';
import 'package:gestor_atletas/ui/widgets/evolution_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, dynamic> row(String id, String date, num w, num h, num s, num imc, {num? offset, num? phvAge}) => {
      'id': id, 'athlete_id': 'a1', 'date': date, 'weight_kg': w, 'height_cm': h, 'sitting_height_cm': s,
      'leg_length_cm': null, 'leg_length_effective': h - s, 'imc': imc, 'imc_z': 0.12, 'imc_categoria': 'Normal',
      'indice_cormico': 51.6, 'indice_esquelico': 93.6, 'perna_altura': 0.48, 'alavanca': 93.6, 'alavanca_manual': null,
      'maturity_offset': offset, 'age_at_phv': phvAge, 'notes': null,
    };

class FakeSource implements MeasurementsSource {
  FakeSource(this.rows, {this.editable = true});
  final List<Map<String, dynamic>> rows;
  final bool editable;
  final inserted = <Map<String, dynamic>>[];
  @override
  Future<List<Map<String, dynamic>>> history(String athleteId) async => rows;
  @override
  Future<void> insert(Map<String, dynamic> r) async {
    inserted.add(r);
    rows.add(row('new', r['date'] as String, r['weight_kg'] as num, r['height_cm'] as num, 79, 18.6));
  }
  @override
  Future<bool> canEdit(String athleteId) async => editable;
  @override
  Future<String?> alavancaFormula() async => 'esquelico';
}

// Unused by the tab when a repository is injected; built outside the fake-async test zone so its timers do not leak into tests.
late final SupabaseClient client;

Future<FakeSource> open(WidgetTester t, {List<Map<String, dynamic>>? rows, bool editable = true, double width = 400}) async {
  final src = FakeSource(rows ??
      [
        row('m1', '2026-06-01', 39.0, 147.0, 76.0, 18.0),
        row('m2', '2026-09-01', 40.8, 149.5, 77.2, 18.3),
        row('m3', '2026-12-01', 42.5, 152.0, 78.5, 18.4, offset: -1.23, phvAge: 13.4),
      ],
      editable: editable);
  final repo = MeasurementsRepository(src, nowUtc: () => DateTime.utc(2026, 12, 11, 10));
  await t.binding.setSurfaceSize(Size(width, 2400));
  await t.pumpWidget(MaterialApp(home: Scaffold(body: BiometricosTab(athleteId: 'a1', client: client, repository: repo))));
  await t.pumpAndSettle();
  return src;
}

EvolutionPainter painter(WidgetTester t) =>
    t.widget<CustomPaint>(find.descendant(of: find.byType(EvolutionChart), matching: find.byType(CustomPaint))).painter! as EvolutionPainter;

void main() {
  setUpAll(() => client = SupabaseClient('https://example.test', 'publishable-test'));
  tearDownAll(() => client.dispose());

  testWidgets('latest values with pt decimals, WHO category and PHV with its error', (t) async {
    await open(t);
    expect(find.text('Última medição: 01/12/2026'), findsOneWidget);
    expect(find.text('42,5 kg'), findsWidgets);
    expect(find.text('152,0 cm'), findsWidgets);
    expect(find.text('78,5 cm'), findsWidgets);
    expect(find.text('18,4'), findsWidgets);
    expect(find.text('Normal'), findsOneWidget);
    expect(find.text('OMS IMC-idade, z = 0,1'), findsOneWidget);
    expect(find.text('51,6'), findsOneWidget);
    expect(find.text('Alavanca (esquélico)'), findsOneWidget);
    expect(find.text('−1,2 anos ±0,5 anos'), findsOneWidget);
    expect(find.text('13,4 anos'), findsOneWidget);
  });

  testWidgets('the chart draws one point per measurement and labels the latest; the metric is selectable', (t) async {
    await open(t);
    var p = painter(t);
    expect(p.points, hasLength(3));
    expect(p.drawnPoints, hasLength(3));
    expect(p.latestLabel, '42,5 kg');
    await t.tap(find.descendant(of: find.byKey(const Key('chart-metric')), matching: find.text('Altura')));
    await t.pumpAndSettle();
    p = painter(t);
    expect(p.drawnPoints, hasLength(3));
    expect(p.latestLabel, '152,0 cm');
    await t.tap(find.descendant(of: find.byKey(const Key('chart-metric')), matching: find.text('IMC')));
    await t.pumpAndSettle();
    expect(painter(t).latestLabel, '18,4');
  });

  testWidgets('history lists every measurement, newest first', (t) async {
    await open(t);
    final dates = ['01/12/2026', '01/09/2026', '01/06/2026'];
    final ys = [for (final d in dates) t.getTopLeft(find.text(d)).dy];
    expect(ys, orderedEquals([...ys]..sort()));
  });

  testWidgets('a height of 0 or above 230 cm is refused with "Altura fora do intervalo"', (t) async {
    final src = await open(t);
    await t.tap(find.text('+ Nova medição'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('m-height')), '0');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text('Altura fora do intervalo'), findsOneWidget);
    await t.enterText(find.byKey(const Key('m-height')), '231');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text('Altura fora do intervalo'), findsOneWidget);
    expect(src.inserted, isEmpty);
  });

  testWidgets('a valid measurement is saved, then shown and charted', (t) async {
    final src = await open(t);
    await t.tap(find.text('+ Nova medição'));
    await t.pumpAndSettle();
    expect(find.text('11/12/2026'), findsOneWidget); // today in Lisbon by default
    await t.enterText(find.byKey(const Key('m-weight')), '43,1');
    await t.enterText(find.byKey(const Key('m-height')), '152,6');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(src.inserted.single, {'athlete_id': 'a1', 'date': '2026-12-11', 'weight_kg': 43.1, 'height_cm': 152.6});
    expect(find.text('Medição guardada'), findsOneWidget);
    expect(find.text('Última medição: 11/12/2026'), findsOneWidget);
    expect(painter(t).drawnPoints, hasLength(4));
    expect(painter(t).latestLabel, '43,1 kg');
  });

  testWidgets('read-only athlete (other group in by_group mode) has no "+ Nova medição"', (t) async {
    await open(t, editable: false);
    expect(find.text('+ Nova medição'), findsNothing);
  });

  testWidgets('no measurements yet', (t) async {
    await open(t, rows: []);
    expect(find.text('Ainda sem medições.'), findsOneWidget);
    expect(find.byType(EvolutionChart), findsNothing);
    expect(find.text('+ Nova medição'), findsOneWidget);
  });

  testWidgets('fits a 360 pt phone without overflow, form included', (t) async {
    await open(t, width: 360);
    expect(t.takeException(), isNull);
    await t.tap(find.text('+ Nova medição'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
