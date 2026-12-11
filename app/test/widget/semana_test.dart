import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/sessions_repository.dart';
import 'package:gestor_atletas/ui/screens/semana.dart';

class FakeSource implements SessionsSource {
  @override
  Future<List<Map<String, dynamic>>> sessionsBetween(DateTime fromUtc, DateTime toUtc) async => [
        {'id': 'a', 'group_id': 'g1', 'starts_at': '2026-12-10T18:15:00Z', 'slot_date': '2026-12-10', 'cancelled': false,
          'segment': 'corrida', 'duration_minutes': 45, 'location': 'Pista de Atletismo', 'notes': null, 'groups': {'name': 'Iniciação 1'}},
        {'id': 'b', 'group_id': 'g2', 'starts_at': '2026-12-10T19:15:00Z', 'slot_date': '2026-12-10', 'cancelled': false,
          'segment': 'natacao', 'duration_minutes': 50, 'location': 'Piscina do Fontelo', 'notes': null, 'groups': {'name': 'Formação'}},
        {'id': 'c', 'group_id': 'g1', 'starts_at': '2026-12-10T20:10:00Z', 'slot_date': '2026-12-10', 'cancelled': true,
          'segment': 'natacao', 'duration_minutes': 50, 'location': 'Piscina', 'notes': 'piscina fechada', 'groups': {'name': 'Iniciação 1'}},
      ];
  @override
  Future<Set<String>> myGroupIds() async => {'g1'};
}

void main() {
  testWidgets('opens on today with my groups, shows "Agora" and a cancelled session, and can show all groups', (t) async {
    await t.pumpWidget(MaterialApp(
      home: SemanaScreen(repo: SessionsRepository(FakeSource()), now: () => DateTime.utc(2026, 12, 10, 18, 30)),
    ));
    await t.pumpAndSettle();

    expect(find.text('7 – 13 dezembro 2026'), findsOneWidget);
    expect(find.text('Hoje · quinta-feira'), findsOneWidget);
    expect(find.text('18:15–19:00 · Corrida'), findsOneWidget);
    expect(find.text('Agora'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
    expect(find.text('piscina fechada'), findsOneWidget);
    expect(find.text('19:15–20:05 · Natação'), findsNothing); // Formação is not my group

    await t.tap(find.text('Os meus grupos'));
    await t.pumpAndSettle();
    await t.tap(find.text('Todos os grupos').last);
    await t.pumpAndSettle();
    expect(find.text('19:15–20:05 · Natação'), findsOneWidget);
  });

  testWidgets('the next week arrow moves to the following week', (t) async {
    await t.pumpWidget(MaterialApp(
      home: SemanaScreen(repo: SessionsRepository(FakeSource()), now: () => DateTime.utc(2026, 12, 10, 12)),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Semana seguinte'));
    await t.pumpAndSettle();
    expect(find.text('14 – 20 dezembro 2026'), findsOneWidget);
  });
}
