import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/attendance_repository.dart';
import 'package:gestor_atletas/ui/screens/treino_extra.dart';

void main() {
  test('Lisbon wall time to UTC, winter and summer', () {
    expect(lisbonWallToUtc(DateTime(2026, 12, 10), 19, 15), DateTime.utc(2026, 12, 10, 19, 15));
    expect(lisbonWallToUtc(DateTime(2027, 7, 6), 19, 15), DateTime.utc(2027, 7, 6, 18, 15));
  });

  testWidgets('needs a group, then creates the session in Lisbon time', (t) async {
    NewSession? made;
    await t.pumpWidget(MaterialApp(
      home: TreinoExtraScreen(
        day: DateTime(2027, 7, 6),
        groups: const [('g1', 'Iniciação 1'), ('g2', 'Formação')],
        initialTime: const TimeOfDay(hour: 19, minute: 15),
        onCreate: (s) async => made = s,
      ),
    ));
    await t.tap(find.text('Criar treino'));
    await t.pumpAndSettle();
    expect(find.text('Escolha o grupo'), findsOneWidget);
    expect(made, isNull);

    await t.tap(find.text('Grupo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Formação').last);
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Local'), 'Piscina');
    await t.tap(find.text('Criar treino'));
    await t.pumpAndSettle();
    expect(made!.groupId, 'g2');
    expect(made!.startsAt, DateTime.utc(2027, 7, 6, 18, 15));
    expect(made!.durationMinutes, 60);
    expect(made!.location, 'Piscina');
  });
}
