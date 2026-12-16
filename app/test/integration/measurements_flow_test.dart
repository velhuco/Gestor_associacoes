// Local Supabase stack only (see auth_flow_test.dart); skipped without SUPABASE_* env.
@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/measurements_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final env = Platform.environment;
  final url = env['SUPABASE_URL'], anon = env['SUPABASE_ANON_KEY'], service = env['SUPABASE_SERVICE_KEY'];
  final skip = (url == null || anon == null || service == null) ? 'local Supabase stack not configured' : null;

  test('a coach adds a measurement and reads it back from v_body_measurements with BMI computed', () async {
    const opts = AuthClientOptions(autoRefreshToken: false);
    final svc = SupabaseClient(url!, service!, authOptions: opts);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final email = 'coach-bio-$stamp@test.local', pass = 'P$stamp-x';
    final otherEmail = 'coach-bio2-$stamp@test.local';
    final id = (await svc.auth.admin.createUser(AdminUserAttributes(email: email, password: pass, emailConfirm: true, appMetadata: {'role': 'coach'}))).user!.id;
    final other = (await svc.auth.admin.createUser(AdminUserAttributes(email: otherEmail, password: pass, emailConfirm: true, appMetadata: {'role': 'coach'}))).user!.id;
    String? athlete;
    try {
      final group = (await svc.from('groups').select('id').eq('active', true).order('sort_order').limit(1).single())['id'] as String;
      await svc.from('coach_groups').insert({'coach_id': id, 'group_id': group});
      athlete = (await svc.from('athletes').insert({
        'first_name': 'Bia', 'last_name': 'Bio$stamp', 'group_id': group, 'sex': 'F', 'date_of_birth': '2014-03-05',
      }).select('id').single())['id'] as String;
      final mode = (await svc.from('club_settings').select('group_mode').single())['group_mode'] as String;

      final coach = SupabaseClient(url, anon!, authOptions: opts);
      await coach.auth.signInWithPassword(email: email, password: pass);
      final repo = MeasurementsRepository(SupabaseMeasurementsSource(coach));

      expect(await repo.canEdit(athlete), isTrue);
      expect(await repo.alavancaFormula(), isIn(['esquelico', 'perna_altura', 'manual']));
      await repo.add(athlete, date: DateTime(2026, 9, 1), weightKg: 38, heightCm: 146);
      await repo.add(athlete, date: DateTime(2026, 12, 1), weightKg: 40, heightCm: 150, sittingHeightCm: 78);

      final list = await repo.history(athlete);
      expect(list.map((m) => m.date), [DateTime(2026, 9, 1), DateTime(2026, 12, 1)]);
      final last = list.last;
      expect(last.weightKg, 40.0);
      expect(last.imc, 17.8); // 40 / 1.5²
      expect(last.indiceCormico, 52.0);
      expect(last.indiceEsquelico, 92.3);
      expect(last.legLengthEffective, 72.0);
      expect(last.imcCategoria, isNotNull);
      expect(last.maturityOffset, isNotNull); // girl, 12.7 years: Moore et al.
      expect(last.ageAtPhv, isNotNull);

      // same day twice: refused with a readable message, not a raw database error
      await expectLater(
        repo.add(athlete, date: DateTime(2026, 12, 1), weightKg: 41),
        throwsA(isA<MeasurementInvalid>().having((e) => e.errors['date'], 'date', 'Já existe uma medição nesta data')),
      );

      // a coach of no group can still read, and may edit only in open mode
      final o = SupabaseClient(url, anon, authOptions: opts);
      await o.auth.signInWithPassword(email: otherEmail, password: pass);
      final otherRepo = MeasurementsRepository(SupabaseMeasurementsSource(o));
      expect(await otherRepo.history(athlete), hasLength(2));
      expect(await otherRepo.canEdit(athlete), mode == 'open');
    } finally {
      if (athlete != null) await svc.from('athletes').delete().eq('id', athlete); // measurements cascade
      await svc.auth.admin.deleteUser(id);
      await svc.auth.admin.deleteUser(other);
    }
  }, skip: skip);
}
