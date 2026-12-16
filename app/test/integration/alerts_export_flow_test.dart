// Local Supabase stack only (see auth_flow_test.dart); skipped without SUPABASE_* env.
// The stack is shared: rows get unique names and are deleted at the end; club_settings and app_config are never changed,
// so the group-mode branch that runs depends on the stack's current mode.
// The export-xlsx part needs `npx supabase functions serve`; it is skipped when the function does not answer.
@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/alerts_repository.dart';
import 'package:gestor_atletas/data/athletes_repository.dart' show dbDate;
import 'package:gestor_atletas/data/exports_repository.dart';
import 'package:gestor_atletas/ui/home.dart';
import 'package:gestor_atletas/util/lisbon_time.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Version extends SupabaseVersionSource {
  _Version(super.sb);
  @override
  Future<String> currentVersion() async => '0.0.1';
}

void main() {
  final env = Platform.environment;
  final url = env['SUPABASE_URL'], anon = env['SUPABASE_ANON_KEY'], service = env['SUPABASE_SERVICE_KEY'];
  final skip = (url == null || anon == null || service == null) ? 'local Supabase stack not configured' : null;
  const opts = AuthClientOptions(autoRefreshToken: false);

  late SupabaseClient svc, coach;
  late String coachId, g1, g2;
  final athleteIds = <String>[];
  late int stamp;

  setUpAll(() async {
    if (skip != null) return;
    svc = SupabaseClient(url!, service!, authOptions: opts);
    stamp = DateTime.now().microsecondsSinceEpoch;
    final email = 'coach-alerts-$stamp@test.local', pass = 'P$stamp-x';
    coachId = (await svc.auth.admin.createUser(AdminUserAttributes(email: email, password: pass, emailConfirm: true, appMetadata: {'role': 'coach'}))).user!.id;
    final groups = await svc.from('groups').select('id').eq('active', true).order('sort_order');
    g1 = groups[0]['id'] as String;
    g2 = groups[1]['id'] as String;
    await svc.from('coach_groups').insert({'coach_id': coachId, 'group_id': g1});
    final today = lisbonToday(DateTime.now().toUtc());
    final rows = await svc.from('athletes').insert([
      {'first_name': 'Expirado', 'last_name': 'Alerta$stamp', 'group_id': g1, 'medical_exam_expiry': dbDate(today.subtract(const Duration(days: 5)))},
      {'first_name': 'Quase', 'last_name': 'Alerta$stamp', 'group_id': g1, 'licence_expiry': dbDate(today.add(const Duration(days: 10)))},
      {'first_name': 'Longe', 'last_name': 'Alerta$stamp', 'group_id': g1, 'licence_expiry': dbDate(today.add(const Duration(days: 90)))},
      {'first_name': 'Outro', 'last_name': 'Alerta$stamp', 'group_id': g2, 'licence_expiry': dbDate(today.add(const Duration(days: 3)))},
    ]).select('id');
    athleteIds.addAll([for (final r in rows) r['id'] as String]);
    coach = SupabaseClient(url, anon!, authOptions: opts);
    await coach.auth.signInWithPassword(email: email, password: pass);
  });

  tearDownAll(() async {
    if (skip != null) return;
    await coach.auth.signOut();
    if (athleteIds.isNotEmpty) await svc.from('athletes').delete().inFilter('id', athleteIds);
    await svc.auth.admin.deleteUser(coachId);
  });

  test('alerts: only my groups, expired before expiring, 90 days away not listed', () async {
    final s = await AlertsRepository(SupabaseAlertsSource(coach)).load(lisbonToday(DateTime.now().toUtc()));
    List<String> mine(List<AlertItem> l) => [for (final a in l) if (a.athleteName.endsWith('$stamp')) '${a.athleteName} ${a.kind.db}'];
    expect(mine(s.expired), ['Expirado Alerta$stamp medical']);
    expect(mine(s.expiring), ['Quase Alerta$stamp licence']);
    expect([...s.expired, ...s.expiring].every((a) => a.groupId == g1), isTrue);
  }, skip: skip);

  test('version banner reads app_config as a coach and stays hidden unless a newer version is set', () async {
    final cfg = await SupabaseVersionSource(coach).appConfig();
    expect(cfg.keys, containsAll(['latest_app_version', 'apk_url']));
    final latest = cfg['latest_app_version']!, link = Uri.tryParse(cfg['apk_url']!);
    final expectShown = isNewerVersion(latest, '0.0.1') && link != null && link.host.isNotEmpty;
    expect(await checkForUpdate(_Version(coach)) != null, expectShown);
  }, skip: skip);

  test('export: scopes follow the group mode; own downloads an xlsx; all is refused in by_group, allowed in open', () async {
    final mode = (await svc.from('club_settings').select('group_mode').single())['group_mode'] as String;
    final dir = await Directory.systemTemp.createTemp('export-it');
    addTearDown(() => dir.delete(recursive: true));
    final repo = ExportsRepository(SupabaseExportsSource(coach), tempDir: () async => dir);
    expect(await repo.scopes(), mode == 'open' ? [ExportScope.own, ExportScope.all] : [ExportScope.own]);
    expect((await repo.account()).name, startsWith('coach-alerts-$stamp'));

    final File f;
    try {
      f = await repo.download(ExportScope.own);
    } on ExportError catch (e) {
      if (e.message.contains('erro 503') || e.message.contains('erro 404') || e.message.contains('erro 502')) {
        markTestSkipped('export-xlsx is not served locally: ${e.message}');
        return;
      }
      rethrow;
    }
    expect(f.path, matches(RegExp(r'-own-\d{4}-\d{2}-\d{2}\.xlsx$')));
    final bytes = await f.readAsBytes();
    expect(bytes.sublist(0, 2), [0x50, 0x4b], reason: 'xlsx is a zip');
    if (mode == 'by_group') {
      await expectLater(repo.download(ExportScope.all),
          throwsA(isA<ExportError>().having((e) => e.message, 'message', 'Só pode exportar os seus grupos')));
    } else {
      expect((await repo.download(ExportScope.all)).path, matches(RegExp(r'-all-\d{4}-\d{2}-\d{2}\.xlsx$')));
    }
  }, skip: skip);
}
