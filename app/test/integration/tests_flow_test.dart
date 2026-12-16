// Local Supabase stack only (see auth_flow_test.dart); skipped without SUPABASE_* env.
@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/util/test_value.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final env = Platform.environment;
  final url = env['SUPABASE_URL'], anon = env['SUPABASE_ANON_KEY'], service = env['SUPABASE_SERVICE_KEY'];
  final skip = (url == null || anon == null || service == null) ? 'local Supabase stack not configured' : null;
  const opts = AuthClientOptions(autoRefreshToken: false);

  late SupabaseClient svc, coach;
  late String coachId, group, a1, a2, a3;
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final testIds = <String>[];

  setUpAll(() async {
    if (skip != null) return;
    svc = SupabaseClient(url!, service!, authOptions: opts);
    final email = 'coach-tests-$stamp@test.local', pass = 'P$stamp-x';
    coachId = (await svc.auth.admin.createUser(AdminUserAttributes(email: email, password: pass, emailConfirm: true, appMetadata: {'role': 'coach'}))).user!.id;
    group = (await svc.from('groups').select('id').eq('active', true).order('sort_order').limit(1).single())['id'] as String;
    await svc.from('coach_groups').insert({'coach_id': coachId, 'group_id': group});
    final aths = await svc.from('athletes').insert([
      {'first_name': 'Ana', 'last_name': 'Teste$stamp', 'group_id': group},
      {'first_name': 'Rui', 'last_name': 'Teste$stamp', 'group_id': group},
      {'first_name': 'Zé', 'last_name': 'SemResultado$stamp', 'group_id': group},
    ]).select('id, first_name');
    String idOf(String n) => aths.firstWhere((a) => a['first_name'] == n)['id'] as String;
    a1 = idOf('Ana');
    a2 = idOf('Rui');
    a3 = idOf('Zé');
    coach = SupabaseClient(url, anon!, authOptions: opts);
    await coach.auth.signInWithPassword(email: email, password: pass);
  });

  tearDownAll(() async {
    if (skip != null) return;
    final ids = [a1, a2, a3];
    await svc.from('test_results').delete().inFilter('athlete_id', ids);
    if (testIds.isNotEmpty) await svc.from('tests').delete().inFilter('id', testIds);
    await svc.from('athletes').delete().inFilter('id', ids); // assessments and race results cascade
    await svc.auth.admin.deleteUser(coachId);
  });

  test('a coach creates a test, reads bests and the group comparison, saves an assessment, sees race results', () async {
    final repo = TestsRepository(SupabaseTestsSource(coach));

    final swim = await repo.createTest(NewTest(name: '50 m livres $stamp', segment: 'natacao', unit: TestUnit.time, better: BetterDir.lower));
    final jump = await repo.createTest(NewTest(name: 'Salto $stamp', segment: 'outro', unit: TestUnit.distance, better: BetterDir.higher, description: 'Salto em comprimento'));
    testIds.addAll([swim, jump]);
    // batchSave is A10: results go in directly, as the coach, so RLS applies.
    await coach.from('test_results').insert([
      {'test_id': swim, 'athlete_id': a1, 'date': '2026-10-01', 'value': 42.0},
      {'test_id': swim, 'athlete_id': a1, 'date': '2026-11-01', 'value': parseTestValue('0:40,8', TestUnit.time)},
      {'test_id': swim, 'athlete_id': a2, 'date': '2026-11-01', 'value': parseTestValue('39.9', TestUnit.time)},
      {'test_id': jump, 'athlete_id': a1, 'date': '2026-10-01', 'value': 3.1},
      {'test_id': jump, 'athlete_id': a1, 'date': '2026-11-01', 'value': parseTestValue('2,9', TestUnit.distance)},
    ]);

    final h = await repo.testHistory(a1);
    final hs = h.firstWhere((x) => x.test.id == swim), hj = h.firstWhere((x) => x.test.id == jump);
    expect((hs.latest, hs.best, hs.isPersonalBest), (40.8, 40.8, true));
    expect(hs.results.map((r) => r.value), [40.8, 42.0]);
    expect(hs.test.unit, TestUnit.time);
    expect((hj.latest, hj.best, hj.isPersonalBest), (2.9, 3.1, false));
    expect(hj.bestDate, DateTime(2026, 10, 1));
    expect(hj.test.better, BetterDir.higher);

    final cmp = await repo.groupComparison(swim, group);
    final mine = [for (final r in cmp) if ([a1, a2, a3].contains(r.athlete.id)) r.athlete.id];
    expect(mine, [a2, a1, a3]);
    final firstWithout = cmp.indexWhere((r) => r.best == null);
    expect(cmp.skip(firstWithout).every((r) => r.best == null), isTrue, reason: 'athletes without a result come last');
    expect(cmp.firstWhere((r) => r.athlete.id == a1).latest, 40.8);

    await repo.saveAssessment(a1, 'natacao', 4, 'Boa técnica', date: DateTime(2026, 12, 11));
    final saved = await svc.from('assessments').select('segment, score, comment, date, coach_id').eq('athlete_id', a1).single();
    expect(saved, {'segment': 'natacao', 'score': 4, 'comment': 'Boa técnica', 'date': '2026-12-11', 'coach_id': coachId});
    expect((await repo.assessments(a1)).single.score, 4);

    await svc.from('race_results').insert({
      'athlete_id': a1, 'date': '2026-12-06', 'event_name': 'Prova $stamp', 'distance': 'Supersprint',
      'overall_seconds': 1930, 'swim_seconds': 302.5, 'position_overall': 7,
    });
    final races = await repo.raceResults(a1);
    expect(races.single.eventName, 'Prova $stamp');
    expect(formatTestValue(races.single.overallSeconds!, TestUnit.time), '32:10');
    expect(races.single.swimSeconds, 302.5);
  }, skip: skip);

  test('Dart parseTestValue agrees with SQL parse_test_value (called as the coach)', () async {
    Future<double?> sql(String v, TestUnit u) async {
      try {
        return ((await coach.rpc('parse_test_value', params: {'p': v, 'p_unit': u.db})) as num).toDouble();
      } on PostgrestException catch (e) {
        expect(e.message, startsWith('Valor inválido'));
        return null;
      }
    }

    final cases = <(String, TestUnit)>[
      for (final v in ['1:05.3', '1:05,3', '65.3', '65,3', '1:02:03', '1:02:03,5', '0:40,8', '32:10', '1:5', ' 1:05,3 ', '1:59,9',
          '1:75', '1.05.3', '1:60', '1:59:60', '1:60:00', '1:2:3:4', '1:005', ':05', '1:', '-5', '1,05,3', '0:4.', '.5', 'abc', ''])
        (v, TestUnit.time),
      for (final v in ['12,5', '12.5', '25', '-3,25', '1:05', '12,', ',5', '+3', 'x']) (v, TestUnit.distance),
      ('7', TestUnit.reps),
      ('8,5', TestUnit.points),
    ];
    for (final (v, u) in cases) {
      expect(parseTestValue(v, u), await sql(v, u), reason: '"$v" (${u.db})');
    }
  }, skip: skip);

  test('batch entry saves a result per athlete and the bests follow', () async {
    final repo = TestsRepository(SupabaseTestsSource(coach));
    final run = await repo.createTest(NewTest(name: '1000 m $stamp', segment: 'corrida', unit: TestUnit.time, better: BetterDir.lower));
    testIds.add(run);
    expect((await repo.activeTests()).any((t) => t.id == run), isTrue);

    expect(await repo.batchSave(run, DateTime(2026, 11, 2), {a1: parseTestValue('3:40', TestUnit.time)!, a2: 225.5}), 2);
    expect(await repo.batchSave(run, DateTime(2026, 12, 1), {a1: parseTestValue('3:35,2', TestUnit.time)!}), 1);

    final rows = await svc.from('test_results').select('athlete_id, date, value, recorded_by').eq('test_id', run).order('date');
    expect(rows.length, 3);
    expect(rows.every((r) => r['recorded_by'] == coachId), isTrue);
    final cmp = {for (final r in await repo.groupComparison(run, group)) r.athlete.id: r};
    expect((cmp[a1]!.best, cmp[a1]!.latest), (215.2, 215.2));
    expect(cmp[a2]!.best, 225.5);
    expect(cmp[a3]!.best, isNull);
    expect(isNewBest(214, cmp[a1]!.best, BetterDir.lower), isTrue);
  }, skip: skip);
}
