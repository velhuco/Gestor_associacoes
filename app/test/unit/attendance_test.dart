import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/attendance_repository.dart';
import 'package:gestor_atletas/data/offline_queue.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSink implements AttendanceSource {
  bool online = true;
  final sent = <(String, Map<String, AttendanceStatus>)>[];
  @override
  Future<void> upsertAttendance(String sessionId, Map<String, AttendanceStatus> marks) async {
    if (!online) throw const OfflineError();
    sent.add((sessionId, Map.of(marks)));
  }
  @override
  Future<List<RosterAthlete>> roster(String groupId) async => [];
  @override
  Future<Map<String, AttendanceStatus>> marks(String sessionId) async => {};
  @override
  Future<void> cancelSession(String id, String reason) async {}
  @override
  Future<String> addExtra(NewSession s) async => 'new';
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('summary in Portuguese, skipping empty categories', () {
    const P = AttendanceStatus.present, F = AttendanceStatus.absent, J = AttendanceStatus.excused, R = AttendanceStatus.race;
    expect(attendanceSummary([P, P, P, P, F, J, R]), '4 presentes · 1 falta · 1 justificada · 1 em prova');
    expect(attendanceSummary([P, F, F]), '1 presente · 2 faltas');
    expect(attendanceSummary([]), 'Nenhuma presença marcada');
    expect(AttendanceStatus.race.code, 'Pr');
    expect(AttendanceStatus.race.db, 'race');
    expect(AttendanceStatus.fromDb('excused'), AttendanceStatus.excused);
  });

  test('saving online sends at once', () async {
    final sink = FakeSink();
    final repo = AttendanceRepository(sink, await OfflineQueue.open());
    expect(await repo.saveAttendance('s1', {'a': AttendanceStatus.present}), SaveResult.sent);
    expect(sink.sent.length, 1);
  });

  test('offline: enqueue and return pending; a second save replaces it; flush sends one upsert and clears', () async {
    final sink = FakeSink()..online = false;
    final queue = await OfflineQueue.open();
    final repo = AttendanceRepository(sink, queue);
    expect(await repo.saveAttendance('s1', {'a': AttendanceStatus.present}), SaveResult.pending);
    expect(await repo.saveAttendance('s1', {'a': AttendanceStatus.absent, 'b': AttendanceStatus.race}), SaveResult.pending);
    expect(queue.pendingSessionIds, {'s1'});

    // The queue survives an app restart.
    final reopened = AttendanceRepository(sink, await OfflineQueue.open());
    expect(await reopened.flush(), 0); // still offline
    sink.online = true;
    expect(await reopened.flush(), 1);
    expect(sink.sent.length, 1);
    expect(sink.sent.single.$1, 's1');
    expect(sink.sent.single.$2, {'a': AttendanceStatus.absent, 'b': AttendanceStatus.race});
    expect((await OfflineQueue.open()).pendingSessionIds, isEmpty);
  });

  test('saving another session while one is queued flushes the older one first', () async {
    final sink = FakeSink()..online = false;
    final repo = AttendanceRepository(sink, await OfflineQueue.open());
    await repo.saveAttendance('s1', {'a': AttendanceStatus.present});
    sink.online = true;
    expect(await repo.saveAttendance('s2', {'a': AttendanceStatus.excused}), SaveResult.sent);
    expect(sink.sent.map((e) => e.$1), ['s1', 's2']);
  });
}
