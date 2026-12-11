// Local Supabase stack only (see auth_flow_test.dart); skipped without SUPABASE_* env.
// The stack is shared: rows get unique names and are deleted at the end; club_settings is never changed,
// so the group-mode branch that runs depends on the stack's current mode.
@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/attendance_repository.dart';
import 'package:gestor_atletas/data/athletes_repository.dart';
import 'package:gestor_atletas/util/lisbon_time.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final env = Platform.environment;
  final url = env['SUPABASE_URL'], anon = env['SUPABASE_ANON_KEY'], service = env['SUPABASE_SERVICE_KEY'];
  final skip = (url == null || anon == null || service == null) ? 'local Supabase stack not configured' : null;

  test('a coach finds, reads, edits and creates athletes; stale saves are refused', () async {
    const opts = AuthClientOptions(autoRefreshToken: false);
    final svc = SupabaseClient(url!, service!, authOptions: opts);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final email = 'coach-ath-$stamp@test.local', pass = 'P$stamp-x';
    final coachId = (await svc.auth.admin.createUser(AdminUserAttributes(email: email, password: pass, emailConfirm: true, appMetadata: {'role': 'coach'}))).user!.id;
    final groups = await svc.from('groups').select('id').eq('active', true).order('sort_order');
    final g1 = groups[0]['id'] as String, g2 = groups[1]['id'] as String;
    final athleteIds = <String>[];
    final sessionIds = <String>[];
    try {
      await svc.from('coach_groups').insert({'coach_id': coachId, 'group_id': g1});
      final yesterday = toLisbon(DateTime.now().toUtc()).subtract(const Duration(days: 1));
      final rows = await svc.from('athletes').insert([
        {'first_name': 'Joãozinho', 'last_name': 'Integração$stamp', 'group_id': g1, 'ftp_licence': 'IT$stamp', 'membership_number': 'S$stamp',
          'medical_exam_expiry': dbDate(yesterday), 'guardian_phone': '913000111'},
        {'first_name': 'Outro', 'last_name': 'Grupo$stamp', 'group_id': g2},
      ]).select('id');
      final mine = rows[0]['id'] as String, other = rows[1]['id'] as String;
      athleteIds.addAll([mine, other]);
      await svc.from('athlete_private').insert([
        {'athlete_id': mine, 'nif': '123456789', 'address': 'Rua Integração'},
        {'athlete_id': other, 'nif': '987654321'},
      ]);
      await svc.from('athlete_medical').insert({'athlete_id': mine, 'medical_notes': 'Asma ligeira $stamp'});
      final mode = (await svc.from('club_settings').select('group_mode').single())['group_mode'] as String;

      final coach = SupabaseClient(url, anon!, authOptions: opts);
      await coach.auth.signInWithPassword(email: email, password: pass);
      final repo = AthletesRepository(SupabaseAthletesSource(coach));

      // search: accent-insensitive name, FTP licence, membership number
      expect((await repo.list(query: 'joaozinho integracao$stamp')).map((a) => a.id), [mine]);
      expect((await repo.list(query: 'it$stamp')).map((a) => a.id), [mine]);
      expect((await repo.list(query: 'S$stamp')).map((a) => a.id), [mine]);
      final listed = (await repo.list(groupId: g1, query: '$stamp')).single;
      expect(listed.alerts.map((x) => (x.kind, x.expired)), [('medical', true)]);

      // record: private data for the own group, medical notes only through the RPC
      final a = (await repo.get(mine))!;
      expect(a.guardianPhone, '913000111');
      expect(a.private!.nif, '123456789');
      expect(repo.canEdit(a), isTrue);
      expect(await repo.medicalNotes(mine), 'Asma ligeira $stamp');

      final o = (await repo.get(other))!;
      expect(await repo.medicalNotes(other), isNull);
      if (mode == 'by_group') {
        expect(o.private, isNull, reason: 'RLS hides athlete_private from other groups');
        expect(repo.canEdit(o), isFalse);
        await expectLater(repo.save(other, {'phone': '9'}, o.updatedAt), throwsA(isA<NoPermissionError>()));
      } else {
        expect(o.private!.nif, '987654321');
        expect(repo.canEdit(o), isTrue);
      }

      // save, then a save based on the old updated_at is refused
      await repo.save(mine, {'phone': '912345678', 'address': 'Rua Nova 2'}, a.updatedAt);
      final after = (await repo.get(mine))!;
      expect(after.phone, '912345678');
      expect(after.private!.address, 'Rua Nova 2');
      expect(after.updatedAt.isAfter(a.updatedAt), isTrue);
      await expectLater(
        repo.save(mine, {'phone': '911111111'}, a.updatedAt),
        throwsA(isA<StaleRecordError>().having((e) => e.message, 'message', 'Esta ficha foi alterada por outra pessoa. Recarregue.')),
      );
      expect((await svc.from('athletes').select('phone').eq('id', mine).single())['phone'], '912345678');

      // create: group proposed by group_for_age(age_in_season(dob, Lisbon year))
      final year = toLisbon(DateTime.now().toUtc()).year;
      final dob = DateTime(year - 12, 3, 1);
      final expected = await svc.rpc('group_for_age', params: {'p_age': 12}) as String?;
      expect(await repo.proposeGroup(dob), expected);
      if (expected != null && (mode == 'open' || expected == g1)) { // by_group: a coach creates only in their own groups
        final created = await repo.create(NewAthlete(firstName: 'Nova', lastName: 'Atleta$stamp', dateOfBirth: dob));
        athleteIds.add(created);
        final c = await svc.from('athletes').select('group_id, date_of_birth').eq('id', created).single();
        expect(c, {'group_id': expected, 'date_of_birth': dbDate(dob)});
      }

      // attendance history
      final s = (await svc.from('sessions').insert({'group_id': g1, 'starts_at': '2026-07-06T23:30:00Z', 'segment': 'natacao', 'duration_minutes': 60})
          .select('id').single())['id'] as String;
      sessionIds.add(s);
      await svc.from('attendance').insert({'session_id': s, 'athlete_id': mine, 'status': 'race'});
      final h = await repo.attendance(mine);
      expect(h.entries.single.day, DateTime(2026, 7, 7)); // 00:30 in Lisbon
      expect(h.entries.single.status, AttendanceStatus.race);
      expect(h.entries.single.segment, 'natacao');
      expect(h.rate, 1.0);

      await coach.auth.signOut();
    } finally {
      if (sessionIds.isNotEmpty) await svc.from('sessions').delete().inFilter('id', sessionIds);
      if (athleteIds.isNotEmpty) await svc.from('athletes').delete().inFilter('id', athleteIds);
      await svc.auth.admin.deleteUser(coachId);
    }
  }, skip: skip);
}
