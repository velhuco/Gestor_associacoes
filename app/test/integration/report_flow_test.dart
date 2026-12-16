// Local Supabase stack only (see auth_flow_test.dart); skipped without SUPABASE_* env.
// The stack is shared: rows get unique names and are deleted at the end; club_settings is never changed.
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/athletes_repository.dart';
import 'package:gestor_atletas/data/measurements_repository.dart';
import 'package:gestor_atletas/data/tests_repository.dart';
import 'package:gestor_atletas/report/athlete_report.dart';
import 'package:gestor_atletas/report/report_loader.dart';
import 'package:gestor_atletas/util/lisbon_time.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/pdf_text.dart';

/// Counts every read of private data the report might make.
class _SpyAthletes extends SupabaseAthletesSource {
  _SpyAthletes(super.sb);
  int privateReads = 0, medicalReads = 0;

  @override
  Future<Map<String, dynamic>?> privateRow(String id) {
    privateReads++;
    return super.privateRow(id);
  }

  @override
  Future<String?> medicalNotes(String id) {
    medicalReads++;
    return super.medicalNotes(id);
  }
}

void main() {
  final env = Platform.environment;
  final url = env['SUPABASE_URL'], anon = env['SUPABASE_ANON_KEY'], service = env['SUPABASE_SERVICE_KEY'];
  final skip = (url == null || anon == null || service == null) ? 'local Supabase stack not configured' : null;
  const opts = AuthClientOptions(autoRefreshToken: false);

  late SupabaseClient svc, coach;
  late String coachId, athleteId, testId, sessionId;
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final year = toLisbon(DateTime.now().toUtc()).year;
  final secrets = [
    'NIF$stamp', 'Rua Secreta $stamp', '3500-$stamp', 'Aldeia$stamp', 'atleta$stamp@example.pt', 'mae$stamp@example.pt',
    'Epilepsia $stamp', 'Nota interna $stamp', 'Medido de sapatos $stamp', 'Partida falsa $stamp',
  ];

  setUpAll(() async {
    if (skip != null) return;
    svc = SupabaseClient(url!, service!, authOptions: opts);
    final email = 'coach-report-$stamp@test.local', pass = 'P$stamp-x';
    coachId = (await svc.auth.admin.createUser(AdminUserAttributes(email: email, password: pass, emailConfirm: true, appMetadata: {'role': 'coach'}))).user!.id;
    final group = (await svc.from('groups').select('id').eq('active', true).order('sort_order').limit(1).single())['id'] as String;
    await svc.from('coach_groups').insert({'coach_id': coachId, 'group_id': group});
    athleteId = (await svc.from('athletes').insert({
      'first_name': 'Inês', 'last_name': 'Relatório$stamp', 'group_id': group, 'date_of_birth': '${year - 13}-05-04',
      'notes': secrets[7], 'guardian_phone': '913000222',
    }).select('id').single())['id'] as String;
    await svc.from('athlete_private').insert({
      'athlete_id': athleteId, 'nif': secrets[0], 'address': secrets[1], 'postal_code': secrets[2], 'locality': secrets[3],
      'email': secrets[4], 'guardian_email': secrets[5],
    });
    await svc.from('athlete_medical').insert({'athlete_id': athleteId, 'medical_notes': secrets[6]});
    await svc.from('body_measurements').insert({
      'athlete_id': athleteId, 'date': '$year-01-01', 'weight_kg': 42.5, 'height_cm': 152.0, 'sitting_height_cm': 78.5, 'notes': secrets[8],
    });
    testId = (await svc.from('tests').insert({'name': '50 m livres $stamp', 'segment': 'natacao', 'unit': 'time', 'better': 'lower'})
        .select('id').single())['id'] as String;
    await svc.from('test_results').insert([
      {'test_id': testId, 'athlete_id': athleteId, 'date': '$year-01-01', 'value': 41.9},
      {'test_id': testId, 'athlete_id': athleteId, 'date': '$year-01-01', 'value': 40.8, 'notes': secrets[9]},
    ]);
    sessionId = (await svc.from('sessions').insert({'group_id': group, 'starts_at': '$year-01-01T10:00:00Z', 'segment': 'natacao', 'duration_minutes': 60})
        .select('id').single())['id'] as String;
    await svc.from('attendance').insert({'session_id': sessionId, 'athlete_id': athleteId, 'status': 'present'});
    coach = SupabaseClient(url, anon!, authOptions: opts);
    await coach.auth.signInWithPassword(email: email, password: pass);
  });

  tearDownAll(() async {
    if (skip != null) return;
    await coach.auth.signOut();
    await svc.from('sessions').delete().eq('id', sessionId);
    await svc.from('athletes').delete().eq('id', athleteId); // private, medical, measurements, results, attendance cascade
    await svc.from('tests').delete().eq('id', testId);
    await svc.auth.admin.deleteUser(coachId);
  });

  test("a coach's report has the athlete's data and none of the private or medical data", () async {
    final athletes = _SpyAthletes(coach);
    final loader = ReportLoader(
      report: SupabaseReportSource(coach),
      athletes: athletes,
      measurements: SupabaseMeasurementsSource(coach),
      tests: SupabaseTestsSource(coach),
    );
    final inputs = await loader.fetch(athleteId);
    final d = composeReport(inputs, clubName: 'Clube Teste', today: loader.today, period: ReportPeriod.season, biometricsOnly: false);
    expect(athletes.privateReads, 0);
    expect(athletes.medicalReads, 0);

    final groupName = (await svc.from('athletes').select('groups(name)').eq('id', athleteId).single())['groups']['name'] as String;
    final escalao = await svc.rpc('escalao_for', params: {'dob': '${year - 13}-05-04', 'ref_year': year}) as String?;
    expect(d.name, 'Inês Relatório$stamp');
    expect(d.birthYear, year - 13);
    expect(d.groupName, groupName);
    expect(d.escalao, escalao);
    expect(d.minor, isTrue);
    expect(d.measurements!.weightKg!.value, 42.5);
    expect(d.tests.single.best, '0:40,8');
    expect(d.attendance!.rate, 1.0);
    expect(d.debugAllText().join('\n'), allOf([for (final s in secrets) isNot(contains(s))]));

    final bytes = await buildAthleteReport(d, compress: false);
    final text = pdfText(bytes), raw = latin1.decode(bytes);
    expect(text, contains('Inês Relatório$stamp'));
    expect(text, contains(groupName));
    expect(text, contains('42,5 kg / 152,0 cm'));
    expect(text, contains('50 m livres $stamp melhor 0:40,8'));
    expect(text, contains('100% de presença'));
    for (final s in secrets) {
      expect(raw, isNot(contains(s)), reason: '"$s" must not be in the PDF');
    }
    expect(raw, isNot(contains('913000222')));
  }, skip: skip);
}
