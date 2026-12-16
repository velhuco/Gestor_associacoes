import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/util/test_value.dart';

import '../fakes/fake_tests_source.dart';

void main() {
  group('isNewBest', () {
    test('lower is better: only a strictly lower value beats the best', () {
      expect(isNewBest(39.5, 40.8, BetterDir.lower), isTrue);
      expect(isNewBest(40.8, 40.8, BetterDir.lower), isFalse);
      expect(isNewBest(41.0, 40.8, BetterDir.lower), isFalse);
    });
    test('higher is better: only a strictly higher value beats the best', () {
      expect(isNewBest(13, 12.5, BetterDir.higher), isTrue);
      expect(isNewBest(12, 12.5, BetterDir.higher), isFalse);
    });
    test('no previous result is not a record to beat', () {
      expect(isNewBest(40, null, BetterDir.lower), isFalse);
    });
  });

  group('TestsRepository batch entry', () {
    late FakeTestsSource src;
    late TestsRepository repo;
    setUp(() {
      src = FakeTestsSource()
        ..testsById = {
          't2': testRow('t2', '1000 m', segment: 'corrida', unit: 'time', better: 'lower'),
          't1': testRow('t1', '50 m livres', unit: 'time', better: 'lower'),
          't3': testRow('t3', 'Antigo', unit: 'time', better: 'lower', archived: true),
        };
      repo = TestsRepository(src, nowUtc: () => DateTime.utc(2026, 12, 11, 23, 30));
    });

    test('activeTests leaves out archived tests and sorts by name', () async {
      final tests = await repo.activeTests();
      expect([for (final t in tests) t.name], ['1000 m', '50 m livres']);
    });

    test('today is the Lisbon date', () {
      expect(repo.today(), DateTime(2026, 12, 11));
    });

    test('batchSave writes one result per athlete for the test and date', () async {
      final n = await repo.batchSave('t1', DateTime(2026, 12, 9), {'a1': 40.2, 'a2': 65.3});
      expect(n, 2);
      expect(src.resultsSaved, [
        {'test_id': 't1', 'athlete_id': 'a1', 'date': '2026-12-09', 'value': 40.2},
        {'test_id': 't1', 'athlete_id': 'a2', 'date': '2026-12-09', 'value': 65.3},
      ]);
    });

    test('batchSave with no values writes nothing', () async {
      expect(await repo.batchSave('t1', DateTime(2026, 12, 9), {}), 0);
      expect(src.resultsSaved, isEmpty);
    });

    test('batchSave refuses a date in the future', () async {
      expect(() => repo.batchSave('t1', DateTime(2026, 12, 12), {'a1': 40}), throwsArgumentError);
      expect(src.resultsSaved, isEmpty);
    });
  });
}
