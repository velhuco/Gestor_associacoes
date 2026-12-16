// Local Supabase stack only (see auth_flow_test.dart); skipped without SUPABASE_* env.
@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/attendance_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final env = Platform.environment;
  final url = env['SUPABASE_URL'], anon = env['SUPABASE_ANON_KEY'], service = env['SUPABASE_SERVICE_KEY'];
  final skip = (url == null || anon == null || service == null) ? 'local Supabase stack not configured' : null;

  test('a coach saves attendance (with Prova), cancels a session and adds an extra one', () async {
    const opts = AuthClientOptions(autoRefreshToken: false);
    final svc = SupabaseClient(url!, service!, authOptions: opts);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final email = 'coach-att-$stamp@test.local', pass = 'P$stamp-x';
    final id = (await svc.auth.admin.createUser(AdminUserAttributes(email: email, password: pass, emailConfirm: true, appMetadata: {'role': 'coach'}))).user!.id;
    final group = (await svc.from('groups').select('id').eq('active', true).order('sort_order').limit(1).single())['id'] as String;
    await svc.from('coach_groups').insert({'coach_id': id, 'group_id': group});
    final aths = await svc.from('athletes').insert([
      {'first_name': 'Ana', 'last_name': 'Pres$stamp', 'group_id': group},
      {'first_name': 'Rui', 'last_name': 'Prova$stamp', 'group_id': group},
    ]).select('id');
    final a1 = aths[0]['id'] as String, a2 = aths[1]['id'] as String;
    final session = (await svc.from('sessions').insert({'group_id': group, 'starts_at': DateTime.now().toUtc().toIso8601String(), 'segment': 'corrida', 'duration_minutes': 60}).select('id').single())['id'] as String;

    final coach = SupabaseClient(url, anon!, authOptions: opts);
    await coach.auth.signInWithPassword(email: email, password: pass);
    final src = SupabaseAttendanceSource(coach);

    final roster = await src.roster(group);
    expect(roster.map((r) => r.id), containsAll([a1, a2]));
    await src.upsertAttendance(session, {a1: AttendanceStatus.present, a2: AttendanceStatus.race});
    await src.upsertAttendance(session, {a1: AttendanceStatus.excused}); // upsert, not a duplicate
    expect(await src.marks(session), {a1: AttendanceStatus.excused, a2: AttendanceStatus.race});

    await src.cancelSession(session, 'piscina fechada');
    final s = await svc.from('sessions').select('cancelled, notes').eq('id', session).single();
    expect(s, {'cancelled': true, 'notes': 'piscina fechada'});

    final extra = await src.addExtra(NewSession(groupId: group, startsAt: DateTime.utc(2027, 1, 9, 10), segment: 'natacao', durationMinutes: 45, location: 'Piscina'));
    final e = await svc.from('sessions').select('group_id, segment, cancelled').eq('id', extra).single();
    expect(e, {'group_id': group, 'segment': 'natacao', 'cancelled': false});

    await svc.from('sessions').delete().inFilter('id', [session, extra]);
    await svc.from('athletes').delete().inFilter('id', [a1, a2]);
    await svc.auth.admin.deleteUser(id);
  }, skip: skip);
}
