import 'package:supabase_flutter/supabase_flutter.dart';

import '../util/lisbon_time.dart';
import '../util/test_value.dart';

/// Segments that take a coach assessment (the `assessments.segment` check; "outro" is not one).
const assessmentSegments = ['natacao', 'ciclismo', 'corrida', 'transicoes'];

DateTime _date(Object? v) => DateTime.parse(v as String);
DateTime? _dateOrNull(Object? v) => v == null ? null : DateTime.parse(v as String);
double? _num(Object? v) => (v as num?)?.toDouble();
String _isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class RaceResult {
  RaceResult({
    required this.id, required this.date, required this.eventName, this.distance, this.category,
    this.overallSeconds, this.swimSeconds, this.t1Seconds, this.bikeSeconds, this.t2Seconds, this.runSeconds,
    this.positionOverall, this.positionCategory, this.notes,
  });

  factory RaceResult.fromRow(Map<String, dynamic> r) => RaceResult(
        id: r['id'] as String,
        date: _date(r['date']),
        eventName: r['event_name'] as String,
        distance: r['distance'] as String?,
        category: r['category'] as String?,
        overallSeconds: _num(r['overall_seconds']),
        swimSeconds: _num(r['swim_seconds']),
        t1Seconds: _num(r['t1_seconds']),
        bikeSeconds: _num(r['bike_seconds']),
        t2Seconds: _num(r['t2_seconds']),
        runSeconds: _num(r['run_seconds']),
        positionOverall: r['position_overall'] as int?,
        positionCategory: r['position_category'] as int?,
        notes: r['notes'] as String?,
      );

  final String id, eventName;
  final DateTime date;
  final String? distance, category, notes;
  final double? overallSeconds, swimSeconds, t1Seconds, bikeSeconds, t2Seconds, runSeconds;
  final int? positionOverall, positionCategory;
}

/// One test of the club-wide catalogue.
class TestDef {
  TestDef({required this.id, required this.name, required this.segment, required this.unit, required this.better, this.description, this.archived = false});

  factory TestDef.fromRow(Map<String, dynamic> r) => TestDef(
        id: r['id'] as String,
        name: r['name'] as String,
        segment: r['segment'] as String,
        unit: TestUnit.fromDb(r['unit'] as String),
        better: BetterDir.fromDb(r['better'] as String),
        description: r['description'] as String?,
        archived: r['archived'] == true,
      );

  final String id, name, segment;
  final TestUnit unit;
  final BetterDir better;
  final String? description;
  final bool archived;

  String format(num v) => '${formatTestValue(v, unit)}${unitSuffix(unit)}';
}

class TestResult {
  TestResult(this.date, this.value, this.notes);
  final DateTime date;
  final double value;
  final String? notes;
}

/// An athlete's results on one test, newest first, with latest and best from `v_test_bests`.
class TestHistory {
  TestHistory({required this.test, required this.results, required this.latest, required this.latestDate, required this.best, required this.bestDate});
  final TestDef test;
  final List<TestResult> results;
  final double latest, best;
  final DateTime latestDate, bestDate;

  bool get isPersonalBest => latest == best;
}

class Assessment {
  Assessment({required this.id, required this.date, required this.segment, required this.score, this.comment});

  factory Assessment.fromRow(Map<String, dynamic> r) => Assessment(
        id: r['id'] as String,
        date: _date(r['date']),
        segment: r['segment'] as String,
        score: r['score'] as int,
        comment: r['comment'] as String?,
      );

  final String id, segment;
  final DateTime date;
  final int score;
  final String? comment;
}

class AthleteRef {
  const AthleteRef(this.id, this.name);
  final String id, name;
}

class GroupRef {
  const GroupRef(this.id, this.name);
  final String id, name;
}

/// One line of the group comparison; [latest] and [best] are null for an athlete without a result.
class ComparisonRow {
  ComparisonRow({required this.athlete, this.latest, this.latestDate, this.best, this.bestDate});
  final AthleteRef athlete;
  final double? latest, best;
  final DateTime? latestDate, bestDate;
}

class NewTest {
  const NewTest({required this.name, required this.segment, required this.unit, required this.better, this.description, this.targetGroupIds});
  final String name, segment;
  final TestUnit unit;
  final BetterDir better;
  final String? description;
  final List<String>? targetGroupIds;
}

/// Where performance data comes from: Supabase in the app, a fake in tests. Rows as PostgREST returns them.
abstract class TestsSource {
  Future<List<Map<String, dynamic>>> raceResults(String athleteId);

  /// test_results rows with the test embedded as `tests`.
  Future<List<Map<String, dynamic>>> testResults(String athleteId);

  /// v_test_bests rows for these athletes (and only [testId] when given).
  Future<List<Map<String, dynamic>>> testBests({required List<String> athleteIds, String? testId});
  Future<Map<String, dynamic>> test(String testId);
  Future<List<Map<String, dynamic>>> assessments(String athleteId);

  /// Athletes of the group who are not inactive: id, first_name, last_name.
  Future<List<Map<String, dynamic>>> groupAthletes(String groupId);
  Future<List<Map<String, dynamic>>> groups();
  Future<String?> athleteGroupId(String athleteId);
  Future<String> insertTest(Map<String, dynamic> row);
  Future<void> insertAssessment(Map<String, dynamic> row);

  /// The catalogue without archived tests.
  Future<List<Map<String, dynamic>>> tests();

  /// test_results rows, written together.
  Future<void> insertResults(List<Map<String, dynamic>> rows);
}

class SupabaseTestsSource implements TestsSource {
  SupabaseTestsSource(this._sb);
  final SupabaseClient _sb;

  static const _testCols = 'id, name, segment, unit, better, description, archived';

  @override
  Future<List<Map<String, dynamic>>> raceResults(String athleteId) async => List<Map<String, dynamic>>.from(await _sb
      .from('race_results')
      .select('id, date, event_name, distance, category, overall_seconds, swim_seconds, t1_seconds, bike_seconds, t2_seconds, '
          'run_seconds, position_overall, position_category, notes')
      .eq('athlete_id', athleteId)
      .order('date', ascending: false));

  @override
  Future<List<Map<String, dynamic>>> testResults(String athleteId) async => List<Map<String, dynamic>>.from(await _sb
      .from('test_results')
      .select('id, test_id, date, value, notes, tests($_testCols)')
      .eq('athlete_id', athleteId)
      .order('date', ascending: false));

  @override
  Future<List<Map<String, dynamic>>> testBests({required List<String> athleteIds, String? testId}) async {
    if (athleteIds.isEmpty) return [];
    var q = _sb
        .from('v_test_bests')
        .select('athlete_id, test_id, best_value, best_date, latest_value, latest_date, result_count')
        .inFilter('athlete_id', athleteIds);
    if (testId != null) q = q.eq('test_id', testId);
    return List<Map<String, dynamic>>.from(await q);
  }

  @override
  Future<Map<String, dynamic>> test(String testId) => _sb.from('tests').select(_testCols).eq('id', testId).single();

  @override
  Future<List<Map<String, dynamic>>> assessments(String athleteId) async => List<Map<String, dynamic>>.from(await _sb
      .from('assessments')
      .select('id, date, segment, score, comment')
      .eq('athlete_id', athleteId)
      .order('date', ascending: false));

  @override
  Future<List<Map<String, dynamic>>> groupAthletes(String groupId) async => List<Map<String, dynamic>>.from(await _sb
      .from('athletes')
      .select('id, first_name, last_name')
      .eq('group_id', groupId)
      .neq('status', 'inactive')
      .order('first_name')
      .order('last_name'));

  @override
  Future<List<Map<String, dynamic>>> groups() async =>
      List<Map<String, dynamic>>.from(await _sb.from('groups').select('id, name').eq('active', true).order('sort_order'));

  @override
  Future<String?> athleteGroupId(String athleteId) async =>
      (await _sb.from('athletes').select('group_id').eq('id', athleteId).maybeSingle())?['group_id'] as String?;

  @override
  Future<String> insertTest(Map<String, dynamic> row) async => (await _sb.from('tests').insert(row).select('id').single())['id'] as String;

  @override
  Future<void> insertAssessment(Map<String, dynamic> row) => _sb.from('assessments').insert(row);

  @override
  Future<List<Map<String, dynamic>>> tests() async =>
      List<Map<String, dynamic>>.from(await _sb.from('tests').select(_testCols).eq('archived', false).order('name'));

  @override
  Future<void> insertResults(List<Map<String, dynamic>> rows) => _sb.from('test_results').insert(rows);
}

/// Whether [value] beats the athlete's [best] on a test; no previous result is no record to beat.
bool isNewBest(double value, double? best, BetterDir better) =>
    best != null && (better == BetterDir.lower ? value < best : value > best);

/// Lower-is-better tests ascending by best, higher-is-better descending; athletes without a result last.
/// Ties and the athletes without a result are ordered by name.
List<ComparisonRow> sortComparison(List<ComparisonRow> rows, BetterDir better) {
  int byName(ComparisonRow a, ComparisonRow b) => a.athlete.name.toLowerCase().compareTo(b.athlete.name.toLowerCase());
  return [...rows]..sort((a, b) {
      final x = a.best, y = b.best;
      if (x == null || y == null) {
        if (x == null && y == null) return byName(a, b);
        return x == null ? 1 : -1;
      }
      final c = better == BetterDir.lower ? x.compareTo(y) : y.compareTo(x);
      return c != 0 ? c : byName(a, b);
    });
}

class TestsRepository {
  TestsRepository(this._src, {DateTime Function()? nowUtc}) : _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());
  final TestsSource _src;
  final DateTime Function() _nowUtc;

  /// The athlete's race results, newest first.
  Future<List<RaceResult>> raceResults(String athleteId) async =>
      (await _src.raceResults(athleteId)).map(RaceResult.fromRow).toList()..sort((a, b) => b.date.compareTo(a.date));

  /// The athlete's results grouped by test (by test name), newest first, with latest and best from `v_test_bests`.
  Future<List<TestHistory>> testHistory(String athleteId) async {
    final rows = await _src.testResults(athleteId);
    final bests = {for (final b in await _src.testBests(athleteIds: [athleteId])) b['test_id'] as String: b};
    final byTest = <String, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      byTest.putIfAbsent(r['test_id'] as String, () => []).add(r);
    }
    final out = <TestHistory>[];
    for (final e in byTest.entries) {
      final test = TestDef.fromRow(Map<String, dynamic>.from(e.value.first['tests'] as Map));
      final results = [for (final r in e.value) TestResult(_date(r['date']), _num(r['value'])!, r['notes'] as String?)]
        ..sort((a, b) => b.date.compareTo(a.date));
      final b = bests[e.key];
      if (b != null) {
        out.add(TestHistory(
          test: test, results: results,
          latest: _num(b['latest_value'])!, latestDate: _date(b['latest_date']),
          best: _num(b['best_value'])!, bestDate: _date(b['best_date']),
        ));
      } else {
        // Not expected (the view covers every result); worked out here so the tab still shows the test.
        final top = [...results]..sort((a, b) => test.better == BetterDir.lower ? a.value.compareTo(b.value) : b.value.compareTo(a.value));
        out.add(TestHistory(test: test, results: results, latest: results.first.value, latestDate: results.first.date, best: top.first.value, bestDate: top.first.date));
      }
    }
    return out..sort((a, b) => a.test.name.toLowerCase().compareTo(b.test.name.toLowerCase()));
  }

  /// The athlete's assessments, newest first.
  Future<List<Assessment>> assessments(String athleteId) async =>
      (await _src.assessments(athleteId)).map(Assessment.fromRow).toList()..sort((a, b) => b.date.compareTo(a.date));

  /// Records a 1–5 assessment for one of [assessmentSegments], dated today in Lisbon unless [date] is given.
  Future<void> saveAssessment(String athleteId, String segment, int score, String? comment, {DateTime? date}) {
    if (score < 1 || score > 5) throw ArgumentError.value(score, 'score', 'A avaliação vai de 1 a 5');
    if (!assessmentSegments.contains(segment)) throw ArgumentError.value(segment, 'segment', 'Segmento sem avaliação');
    final c = comment?.trim();
    return _src.insertAssessment({
      'athlete_id': athleteId,
      'segment': segment,
      'score': score,
      'comment': (c == null || c.isEmpty) ? null : c,
      'date': _isoDate(date ?? lisbonToday(_nowUtc())),
    });
  }

  /// Adds a test to the club-wide catalogue; returns its id.
  Future<String> createTest(NewTest t) {
    final name = t.name.trim();
    if (name.isEmpty) throw ArgumentError.value(t.name, 'name', 'O teste precisa de um nome');
    final d = t.description?.trim();
    return _src.insertTest({
      'name': name,
      'segment': t.segment,
      'unit': t.unit.db,
      'better': t.better.db,
      'description': (d == null || d.isEmpty) ? null : d,
      'target_group_ids': (t.targetGroupIds == null || t.targetGroupIds!.isEmpty) ? null : t.targetGroupIds,
    });
  }

  /// Today in Lisbon (the default date for new results).
  DateTime today() => lisbonToday(_nowUtc());

  /// Tests that can take new results, by name.
  Future<List<TestDef>> activeTests() async => [for (final r in await _src.tests()) TestDef.fromRow(r)]
    ..removeWhere((t) => t.archived)
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// Writes one result per athlete for [testId] on [date] (not after today); returns how many were written.
  Future<int> batchSave(String testId, DateTime date, Map<String, double> values) async {
    if (DateTime(date.year, date.month, date.day).isAfter(today())) {
      throw ArgumentError.value(date, 'date', 'A data não pode ser futura');
    }
    if (values.isEmpty) return 0;
    final d = _isoDate(date);
    await _src.insertResults([
      for (final e in values.entries) {'test_id': testId, 'athlete_id': e.key, 'date': d, 'value': e.value},
    ]);
    return values.length;
  }

  Future<TestDef> test(String testId) async => TestDef.fromRow(await _src.test(testId));

  Future<List<GroupRef>> groups() async => [for (final g in await _src.groups()) GroupRef(g['id'] as String, g['name'] as String)];

  Future<String?> athleteGroupId(String athleteId) => _src.athleteGroupId(athleteId);

  /// Every athlete of the group with their latest and best on the test, sorted by best (see [sortComparison]).
  Future<List<ComparisonRow>> groupComparison(String testId, String groupId) async {
    final test = await this.test(testId);
    final athletes = [for (final a in await _src.groupAthletes(groupId)) AthleteRef(a['id'] as String, '${a['first_name']} ${a['last_name']}')];
    final bests = {
      for (final b in await _src.testBests(athleteIds: [for (final a in athletes) a.id], testId: testId))
        if (b['test_id'] == testId) b['athlete_id'] as String: b,
    };
    final rows = [
      for (final a in athletes)
        ComparisonRow(
          athlete: a,
          latest: _num(bests[a.id]?['latest_value']),
          latestDate: _dateOrNull(bests[a.id]?['latest_date']),
          best: _num(bests[a.id]?['best_value']),
          bestDate: _dateOrNull(bests[a.id]?['best_date']),
        ),
    ];
    return sortComparison(rows, test.better);
  }
}
