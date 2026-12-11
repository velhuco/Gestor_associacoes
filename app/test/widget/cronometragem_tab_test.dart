import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/ui/screens/atleta/cronometragem_tab.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../fakes/fake_tests_source.dart';

final client = SupabaseClient('http://localhost:54321', 'test-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

Future<void> open(WidgetTester t, FakeTestsSource src) async {
  await t.binding.setSurfaceSize(const Size(400, 1200));
  await t.pumpWidget(MaterialApp(home: Scaffold(body: CronometragemTab(athleteId: 'a1', client: client, repo: TestsRepository(src)))));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('race results newest first, dd/mm/aaaa dates and m:ss,d times', (t) async {
    await open(t, FakeTestsSource()
      ..races = [
        {'id': 'r1', 'date': '2026-09-14', 'event_name': 'Prova Exemplo 2', 'distance': 'Supersprint', 'overall_seconds': 2025, 'position_overall': 9, 'position_category': 4},
        {
          'id': 'r2', 'date': '2026-12-06', 'event_name': 'Prova Exemplo', 'distance': 'Supersprint', 'category': 'Iniciados',
          'overall_seconds': 1930, 'swim_seconds': 302.5, 't1_seconds': 48, 'bike_seconds': 930, 't2_seconds': 31, 'run_seconds': 619,
          'position_overall': 7, 'position_category': 3,
        },
      ]);
    expect(find.text('Prova Exemplo'), findsOneWidget);
    expect(find.text('06/12/2026 · Supersprint · Iniciados'), findsOneWidget);
    expect(find.text('32:10'), findsOneWidget);
    expect(find.text('5:02,5 · 0:48'), findsOneWidget);
    expect(find.text('15:30 · 0:31'), findsOneWidget);
    expect(find.text('10:19'), findsOneWidget);
    expect(find.text('7.º geral · 3.º escalão'), findsOneWidget);
    expect(find.text('14/09/2026 · Supersprint'), findsOneWidget);
    expect(find.text('33:45'), findsOneWidget);
    expect(t.getTopLeft(find.text('Prova Exemplo')).dy, lessThan(t.getTopLeft(find.text('Prova Exemplo 2')).dy));
  });

  testWidgets('no race results', (t) async {
    await open(t, FakeTestsSource());
    expect(find.text('Sem resultados de provas.'), findsOneWidget);
  });
}
