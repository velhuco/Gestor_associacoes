import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/util/test_value.dart';

import '../fakes/fake_tests_source.dart';

void main() {
  late FakeTestsSource src;
  late TestsRepository repo;
  setUp(() {
    src = FakeTestsSource();
    repo = TestsRepository(src);
  });

  group('groupComparison', () {
    test('lower is better: ascending by best, athletes without a result last (by name)', () async {
      src.members['g1'] = [athlete('a1', 'Zé', 'Silva'), athlete('a2', 'Ana', 'Costa'), athlete('a3', 'Rui', 'Sá'), athlete('a4', 'Bea', 'Lima')];
      src.testsById['t1'] = testRow('t1', '50 m livres', unit: 'time', better: 'lower');
      src.bests = [best('a1', 't1', 41.2, 40.8), best('a3', 't1', 39.9, 39.9)];
      final rows = await repo.groupComparison('t1', 'g1');
      expect(rows.map((r) => r.athlete.name), ['Rui Sá', 'Zé Silva', 'Ana Costa', 'Bea Lima']);
      expect(rows.first.best, 39.9);
      expect(rows[1].latest, 41.2);
      expect(rows[2].best, isNull);
    });

    test('higher is better: descending by best', () async {
      src.members['g1'] = [athlete('a1', 'Zé', 'Silva'), athlete('a2', 'Ana', 'Costa'), athlete('a3', 'Rui', 'Sá')];
      src.testsById['t2'] = testRow('t2', 'Salto', unit: 'distance', better: 'higher');
      src.bests = [best('a1', 't2', 2.9, 3.1), best('a2', 't2', 3.4, 3.4)];
      final rows = await repo.groupComparison('t2', 'g1');
      expect(rows.map((r) => r.athlete.id), ['a2', 'a1', 'a3']);
    });

    test('only bests of the group athletes for this test are used', () async {
      src.members['g1'] = [athlete('a1', 'Zé', 'Silva')];
      src.testsById['t1'] = testRow('t1', '50 m livres', unit: 'time', better: 'lower');
      src.bests = [best('a1', 't1', 41.2, 40.8), best('a1', 'other', 1, 1), best('x', 't1', 30, 30)];
      final rows = await repo.groupComparison('t1', 'g1');
      expect(rows.single.best, 40.8);
      expect(src.bestsAskedFor, ['a1']);
    });
  });

  group('saveAssessment', () {
    test('accepts scores 1 to 5 on the four segments', () async {
      await repo.saveAssessment('a1', 'natacao', 1, '  boa técnica ', date: DateTime(2026, 12, 11));
      await repo.saveAssessment('a1', 'transicoes', 5, '');
      expect(src.assessmentsSaved.first, {'athlete_id': 'a1', 'segment': 'natacao', 'score': 1, 'comment': 'boa técnica', 'date': '2026-12-11'});
      expect(src.assessmentsSaved.last['comment'], isNull);
    });

    test('rejects scores outside 1–5 and other segments without calling the server', () async {
      for (final s in [0, 6, -1]) {
        expect(() => repo.saveAssessment('a1', 'natacao', s, null), throwsArgumentError);
      }
      expect(() => repo.saveAssessment('a1', 'outro', 3, null), throwsArgumentError);
      expect(src.assessmentsSaved, isEmpty);
    });
  });

  test('testHistory groups results by test with latest and best from v_test_bests', () async {
    src.results = [
      result('t1', '2026-10-01', 70, testRow('t1', '50 m livres', unit: 'time', better: 'lower')),
      result('t1', '2026-11-01', 65, testRow('t1', '50 m livres', unit: 'time', better: 'lower')),
      result('t2', '2026-10-01', 3.1, testRow('t2', 'Salto', segment: 'outro', unit: 'distance', better: 'higher')),
      result('t2', '2026-11-01', 2.9, testRow('t2', 'Salto', segment: 'outro', unit: 'distance', better: 'higher')),
    ];
    src.bests = [best('a1', 't1', 65, 65, latestDate: '2026-11-01'), best('a1', 't2', 2.9, 3.1, latestDate: '2026-11-01', bestDate: '2026-10-01')];
    final h = await repo.testHistory('a1');
    expect(h.map((x) => x.test.name), ['50 m livres', 'Salto']);
    expect(h[0].results.map((r) => r.value), [65, 70]); // newest first
    expect(h[0].isPersonalBest, isTrue);
    expect(h[1].best, 3.1);
    expect(h[1].latest, 2.9);
    expect(h[1].bestDate, DateTime(2026, 10, 1));
    expect(h[1].isPersonalBest, isFalse);
    expect(h[1].test.unit, TestUnit.distance);
    expect(h[1].test.better, BetterDir.higher);
  });

  test('raceResults newest first, times in seconds', () async {
    src.races = [
      {'id': 'r1', 'date': '2026-09-14', 'event_name': 'Prova Exemplo 2', 'distance': 'Supersprint', 'overall_seconds': 2025},
      {'id': 'r2', 'date': '2026-12-06', 'event_name': 'Prova Exemplo', 'distance': 'Supersprint', 'overall_seconds': 1930, 'swim_seconds': 302.5, 'position_overall': 7},
    ];
    final r = await repo.raceResults('a1');
    expect(r.map((x) => x.eventName), ['Prova Exemplo', 'Prova Exemplo 2']);
    expect(r.first.swimSeconds, 302.5);
    expect(r.first.positionOverall, 7);
    expect(r.first.date, DateTime(2026, 12, 6));
  });

  test('createTest sends the catalogue row and returns its id', () async {
    final id = await repo.createTest(const NewTest(name: ' 400 m livres ', segment: 'natacao', unit: TestUnit.time, better: BetterDir.lower, description: ''));
    expect(id, 'new-test');
    expect(src.testsCreated.single, {'name': '400 m livres', 'segment': 'natacao', 'unit': 'time', 'better': 'lower', 'description': null, 'target_group_ids': null});
    expect(() => repo.createTest(const NewTest(name: ' ', segment: 'natacao', unit: TestUnit.time, better: BetterDir.lower)), throwsArgumentError);
  });
}
