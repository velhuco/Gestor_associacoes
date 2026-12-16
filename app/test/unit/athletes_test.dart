import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/attendance_repository.dart';
import 'package:gestor_atletas/data/athletes_repository.dart';

import '../support/fake_athletes_source.dart';

void main() {
  group('list', () {
    final src = FakeAthletesSource(rows: [
      athleteRow('a1', 'João', 'Simões', ftp: 'L-4521'),
      athleteRow('a2', 'Ana', 'Conceição', group: 'g2', membership: '0173'),
      athleteRow('a3', 'Rui', 'Sócio', group: null, inSchool: false, isMember: true),
    ], alertRows: [
      {'athlete_id': 'a2', 'group_id': 'g2', 'athlete_name': 'Ana Conceição', 'kind': 'medical', 'expiry_date': '2026-11-30', 'state': 'expired'},
    ]);
    final repo = AthletesRepository(src);

    test('accent-insensitive search on name, FTP licence and membership number', () async {
      expect((await repo.list(query: 'joao')).map((a) => a.id), ['a1']);
      expect((await repo.list(query: 'CONCEICAO')).map((a) => a.id), ['a2']);
      expect((await repo.list(query: 'simoes joao')).map((a) => a.id), ['a1']);
      expect((await repo.list(query: '4521')).map((a) => a.id), ['a1']);
      expect((await repo.list(query: '0173')).map((a) => a.id), ['a2']);
      expect(await repo.list(query: 'zzz'), isEmpty);
    });

    test('group filter, members filter and name order', () async {
      expect((await repo.list()).map((a) => a.id), ['a2', 'a1', 'a3']);
      expect((await repo.list(groupId: 'g2')).map((a) => a.id), ['a2']);
      expect((await repo.list(membersOnly: true)).map((a) => a.id), ['a3']);
    });

    test('alerts come from v_expiry_alerts', () async {
      final all = await repo.list();
      expect(all.firstWhere((a) => a.id == 'a2').alerts.single.kind, 'medical');
      expect(all.firstWhere((a) => a.id == 'a1').alerts, isEmpty);
      expect(all.firstWhere((a) => a.id == 'a2').alerts.single.label(DateTime(2026, 12, 11)), 'exame médico expirado');
    });
  });

  group('save', () {
    test('a stale updated_at is refused', () async {
      final src = FakeAthletesSource(rows: [athleteRow('a1', 'João', 'Simões')]);
      final repo = AthletesRepository(src);
      final a = (await repo.get('a1'))!;
      await repo.save('a1', {'phone': '912345678'}, a.updatedAt);
      expect(src.rows.single['phone'], '912345678');
      // a second save with the old timestamp: someone else's change happened in between
      await expectLater(
        repo.save('a1', {'phone': '911111111'}, a.updatedAt),
        throwsA(isA<StaleRecordError>().having((e) => e.message, 'message', 'Esta ficha foi alterada por outra pessoa. Recarregue.')),
      );
      expect(src.rows.single['phone'], '912345678');
    });

    test('private fields go to athlete_private', () async {
      final src = FakeAthletesSource(rows: [athleteRow('a1', 'João', 'Simões')]);
      final repo = AthletesRepository(src);
      final a = (await repo.get('a1'))!;
      await repo.save('a1', {'phone': '912345678', 'nif': '123456789', 'address': 'Rua A'}, a.updatedAt);
      expect(src.privateUpserts['a1'], {'nif': '123456789', 'address': 'Rua A'});
      expect(src.rows.single.containsKey('nif'), isFalse);
    });

    test('a refused update that is not stale is a permission error', () async {
      final src = FakeAthletesSource(mode: 'by_group', mine: {'g1'}, rows: [athleteRow('a1', 'Ana', 'Lopes', group: 'g2')]);
      final repo = AthletesRepository(src);
      final a = (await repo.get('a1'))!;
      await expectLater(repo.save('a1', {'phone': '9'}, a.updatedAt), throwsA(isA<NoPermissionError>()));
    });
  });

  group('canEdit', () {
    final rows = [athleteRow('a1', 'João', 'Simões'), athleteRow('a2', 'Ana', 'Lopes', group: 'g2'), athleteRow('a3', 'Rui', 'Sócio', group: null, inSchool: false)];

    test('open mode: every coach edits everyone', () async {
      final repo = AthletesRepository(FakeAthletesSource(mode: 'open', mine: {'g1'}, rows: rows));
      expect((await repo.list()).every(repo.canEdit), isTrue);
    });

    test('by_group: only the coach\'s own groups', () async {
      final repo = AthletesRepository(FakeAthletesSource(mode: 'by_group', mine: {'g1'}, rows: rows));
      final all = {for (final a in await repo.list()) a.id: repo.canEdit(a)};
      expect(all, {'a1': true, 'a2': false, 'a3': false});
    });

    test('by_group: the admin edits everyone', () async {
      final repo = AthletesRepository(FakeAthletesSource(mode: 'by_group', admin: true, mine: {}, rows: rows));
      expect((await repo.list()).every(repo.canEdit), isTrue);
    });

    test('before the access rules are loaded nothing is editable', () {
      final repo = AthletesRepository(FakeAthletesSource());
      expect(repo.canEdit(Athlete.fromRow(athleteRow('a1', 'João', 'Simões'))), isFalse);
    });
  });

  group('get', () {
    test('another group in by_group mode has no private data', () async {
      final src = FakeAthletesSource(mode: 'by_group', mine: {'g1'}, rows: [athleteRow('a2', 'Ana', 'Lopes', group: 'g2')], private: {
        'a2': {'nif': '123456789', 'address': 'Rua B'},
      });
      final a = (await AthletesRepository(src).get('a2'))!;
      expect(a.private, isNull);
    });

    test('medical notes only through get_medical_notes', () async {
      final src = FakeAthletesSource(rows: [athleteRow('a1', 'João', 'Simões')], medical: {'a1': 'Asma ligeira'});
      final repo = AthletesRepository(src);
      await repo.get('a1');
      expect(src.medicalReads, isEmpty);
      expect(await repo.medicalNotes('a1'), 'Asma ligeira');
      expect(src.medicalReads, ['a1']);
    });
  });

  group('create', () {
    test('the group is proposed from the age in the current Lisbon year', () async {
      final src = FakeAthletesSource();
      // 23:30 UTC on 31 December is still 2026 in Lisbon (UTC+0 in winter).
      final repo = AthletesRepository(src, now: () => DateTime.utc(2026, 12, 31, 23, 30));
      expect(await repo.proposeGroup(DateTime(2014, 6, 1)), 'g1'); // 12 in 2026
      expect(await repo.proposeGroup(DateTime(2012, 6, 1)), 'g2'); // 14
      final id = await repo.create(NewAthlete(firstName: 'Inês', lastName: 'Matos', dateOfBirth: DateTime(2014, 6, 1)));
      expect(src.inserted.single['group_id'], 'g1');
      expect(src.inserted.single['date_of_birth'], '2014-06-01');
      expect(id, 'new1');
    });

    test('an explicit group wins over the proposal', () async {
      final src = FakeAthletesSource();
      await AthletesRepository(src).create(NewAthlete(firstName: 'Inês', lastName: 'Matos', dateOfBirth: DateTime(2014, 6, 1), groupId: 'g2'));
      expect(src.inserted.single['group_id'], 'g2');
    });

    test('a school athlete without a group or birth date is refused', () async {
      await expectLater(AthletesRepository(FakeAthletesSource()).create(const NewAthlete(firstName: 'X', lastName: 'Y')),
          throwsA(isA<ArgumentError>()));
    });
  });

  group('attendance history', () {
    test('rows in Lisbon dates, newest first, with the presence rate', () async {
      Map<String, dynamic> row(String starts, String? slot, String status, {bool cancelled = false}) => {
            'athlete_id': 'a1', 'status': status,
            'sessions': {'starts_at': starts, 'slot_date': slot, 'segment': 'natacao', 'cancelled': cancelled, 'groups': {'name': 'Formação'}},
          };
      final src = FakeAthletesSource(attendanceRows: [
        row('2026-12-03T19:00:00Z', '2026-12-03', 'present'),
        row('2026-07-06T23:30:00Z', null, 'absent'), // 00:30 on 7 July in Lisbon
        row('2026-12-10T19:00:00Z', '2026-12-10', 'race'),
        row('2026-12-08T19:00:00Z', '2026-12-08', 'excused'),
        row('2026-12-09T19:00:00Z', '2026-12-09', 'present', cancelled: true),
      ]);
      final h = await AthletesRepository(src).attendance('a1');
      expect(h.entries.map((e) => e.day), [DateTime(2026, 12, 10), DateTime(2026, 12, 8), DateTime(2026, 12, 3), DateTime(2026, 7, 7)]);
      expect(h.entries.first.status, AttendanceStatus.race);
      expect(h.count(AttendanceStatus.present), 1);
      expect(h.rate, 0.5); // (P + Pr) / all marks
    });

    test('no marks: no rate', () async {
      expect((await AthletesRepository(FakeAthletesSource()).attendance('a1')).rate, isNull);
    });
  });

  test('a failed load surfaces as the source\'s Exception, which the screens catch', () async {
    final repo = AthletesRepository(_FailingAlerts(rows: [athleteRow('a1', 'João', 'Simões')]));
    await expectLater(repo.list(), throwsA(isA<_Offline>()));
    await expectLater(repo.get('a1'), throwsA(isA<_Offline>()));
  });

  test('parsePtDate', () {
    expect(parsePtDate('04/05/2013'), DateTime(2013, 5, 4));
    expect(parsePtDate('4/5/2013'), DateTime(2013, 5, 4));
    expect(parsePtDate('31/02/2013'), isNull);
    expect(parsePtDate('2013-05-04'), isNull);
    expect(parsePtDate(''), isNull);
  });
}

class _Offline implements Exception {}

class _FailingAlerts extends FakeAthletesSource {
  _FailingAlerts({super.rows});
  @override
  Future<List<Map<String, dynamic>>> alerts() async => throw _Offline();
}
