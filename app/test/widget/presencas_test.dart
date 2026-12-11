import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/data/attendance_repository.dart';
import 'package:gestor_atletas/data/offline_queue.dart';
import 'package:gestor_atletas/data/sessions_repository.dart';
import 'package:gestor_atletas/ui/screens/presencas.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSrc implements AttendanceSource {
  bool online = true;
  Map<String, AttendanceStatus>? saved;
  String? cancelReason;
  @override
  Future<List<RosterAthlete>> roster(String groupId) async => [
        for (var i = 1; i <= 7; i++) RosterAthlete('a$i', 'Atleta $i'),
      ];
  @override
  Future<Map<String, AttendanceStatus>> marks(String sessionId) async => {};
  @override
  Future<void> upsertAttendance(String sessionId, Map<String, AttendanceStatus> m) async {
    if (!online) throw const OfflineError();
    saved = m;
  }
  @override
  Future<void> cancelSession(String id, String reason) async => cancelReason = reason;
  @override
  Future<String> addExtra(NewSession s) async => 'x';
}

final session = SessionView.fromRow({
  'id': 's1', 'group_id': 'g1', 'starts_at': '2026-12-10T19:15:00Z', 'slot_date': '2026-12-10', 'cancelled': false,
  'segment': 'corrida', 'duration_minutes': 60, 'location': 'Pista de Atletismo', 'notes': null, 'groups': {'name': 'Formação'},
});

Future<FakeSrc> open(WidgetTester t, {bool online = true}) async {
  SharedPreferences.setMockInitialValues({});
  final src = FakeSrc()..online = online;
  final repo = AttendanceRepository(src, await OfflineQueue.open());
  await t.binding.setSurfaceSize(const Size(400, 1400));
  await t.pumpWidget(MaterialApp(home: PresencasScreen(session: session, repo: repo)));
  await t.pumpAndSettle();
  return src;
}

void main() {
  testWidgets('Todos presentes, per-athlete changes and the summary', (t) async {
    final src = await open(t);
    expect(find.text('Qui 10/12 · 19:15–20:15 · Corrida'), findsOneWidget);
    await t.tap(find.text('Todos presentes'));
    await t.pump();
    expect(find.text('7 presentes'), findsOneWidget);
    await t.tap(find.byKey(const Key('a5-F')));
    await t.tap(find.byKey(const Key('a6-J')));
    await t.tap(find.byKey(const Key('a7-Pr')));
    await t.pump();
    expect(find.text('4 presentes · 1 falta · 1 justificada · 1 em prova'), findsOneWidget);
    await t.tap(find.text('Guardar presenças'));
    await t.pumpAndSettle();
    expect(src.saved!['a7'], AttendanceStatus.race);
    expect(find.text('Presenças guardadas'), findsOneWidget);
  });

  testWidgets('without signal the save is kept and shows "Por enviar (sem rede)"', (t) async {
    await open(t, online: false);
    await t.tap(find.text('Todos presentes'));
    await t.pump();
    await t.tap(find.text('Guardar presenças'));
    await t.pumpAndSettle();
    expect(find.text('Por enviar (sem rede)'), findsOneWidget);
  });

  testWidgets('cancelling asks for a reason', (t) async {
    final src = await open(t);
    await t.tap(find.text('Cancelar treino'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'piscina fechada');
    await t.tap(find.text('Cancelar o treino'));
    await t.pumpAndSettle();
    expect(src.cancelReason, 'piscina fechada');
  });
}
