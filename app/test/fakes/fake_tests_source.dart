import 'package:gestor_atletas/data/tests_repository.dart';

Map<String, dynamic> athlete(String id, String first, String last) => {'id': id, 'first_name': first, 'last_name': last};

Map<String, dynamic> testRow(String id, String name, {String segment = 'natacao', required String unit, required String better, bool archived = false}) =>
    {'id': id, 'name': name, 'segment': segment, 'unit': unit, 'better': better, 'description': null, 'archived': archived};

Map<String, dynamic> best(String athleteId, String testId, num latest, num best, {String latestDate = '2026-11-01', String bestDate = '2026-11-01'}) => {
      'athlete_id': athleteId, 'test_id': testId, 'latest_value': latest, 'latest_date': latestDate,
      'best_value': best, 'best_date': bestDate, 'result_count': 1,
    };

Map<String, dynamic> result(String testId, String date, num value, Map<String, dynamic> test) =>
    {'id': '$testId-$date', 'test_id': testId, 'date': date, 'value': value, 'notes': null, 'tests': test};

/// In-memory [TestsSource] for unit and widget tests.
class FakeTestsSource implements TestsSource {
  List<Map<String, dynamic>> races = [];
  List<Map<String, dynamic>> results = [];
  List<Map<String, dynamic>> bests = [];
  List<Map<String, dynamic>> assessmentRows = [];
  Map<String, Map<String, dynamic>> testsById = {};
  Map<String, List<Map<String, dynamic>>> members = {};
  List<Map<String, dynamic>> groupRows = [{'id': 'g1', 'name': 'Formação'}, {'id': 'g2', 'name': 'Iniciação 1'}];
  String? athleteGroup = 'g1';

  final assessmentsSaved = <Map<String, dynamic>>[];
  final resultsSaved = <Map<String, dynamic>>[];
  Exception? failInsertResults;
  final testsCreated = <Map<String, dynamic>>[];
  List<String>? bestsAskedFor;

  @override
  Future<List<Map<String, dynamic>>> raceResults(String athleteId) async => races;
  @override
  Future<List<Map<String, dynamic>>> testResults(String athleteId) async => results;
  @override
  Future<List<Map<String, dynamic>>> testBests({required List<String> athleteIds, String? testId}) async {
    bestsAskedFor = athleteIds;
    return [for (final b in bests) if (athleteIds.contains(b['athlete_id']) && (testId == null || b['test_id'] == testId)) b];
  }

  @override
  Future<Map<String, dynamic>> test(String testId) async => testsById[testId]!;
  @override
  Future<List<Map<String, dynamic>>> assessments(String athleteId) async => assessmentRows;
  @override
  Future<List<Map<String, dynamic>>> groupAthletes(String groupId) async => members[groupId] ?? [];
  @override
  Future<List<Map<String, dynamic>>> groups() async => groupRows;
  @override
  Future<String?> athleteGroupId(String athleteId) async => athleteGroup;
  @override
  Future<String> insertTest(Map<String, dynamic> row) async {
    testsCreated.add(row);
    testsById['new-test'] = {'id': 'new-test', 'archived': false, ...row};
    return 'new-test';
  }

  @override
  Future<void> insertAssessment(Map<String, dynamic> row) async {
    assessmentsSaved.add(row);
    assessmentRows = [{'id': 'as${assessmentsSaved.length}', ...row}, ...assessmentRows];
  }

  @override
  Future<List<Map<String, dynamic>>> tests() async => [for (final t in testsById.values) if (t['archived'] != true) t];

  @override
  Future<void> insertResults(List<Map<String, dynamic>> rows) async {
    if (failInsertResults != null) throw failInsertResults!;
    resultsSaved.addAll(rows);
  }
}
