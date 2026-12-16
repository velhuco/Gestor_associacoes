// Runs against the local Supabase stack: SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_KEY in the env.
// Skipped when they are absent (app CI has no database).
@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/auth/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final env = Platform.environment;
  final url = env['SUPABASE_URL'], anon = env['SUPABASE_ANON_KEY'], service = env['SUPABASE_SERVICE_KEY'];
  final skip = (url == null || anon == null || service == null) ? 'local Supabase stack not configured' : null;

  test('first sign-in forces a new password, then a revoked session ends', () async {
    final svc = SupabaseClient(url!, service!, authOptions: const AuthClientOptions(autoRefreshToken: false));
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final email = 'coach-$stamp@test.local';
    // Throwaway credentials for a user that exists only for this test.
    final temporary = 'T$stamp-a', chosen = 'N$stamp-b', wrong = 'W$stamp-c';
    final created = await svc.auth.admin.createUser(AdminUserAttributes(
      email: email, password: temporary, emailConfirm: true, appMetadata: {'role': 'coach'},
    ));
    final id = created.user!.id;

    final repo = AuthRepository(SupabaseClient(url, anon!, authOptions: const AuthClientOptions(autoRefreshToken: false)));
    await expectLater(repo.signIn(email, wrong), throwsA(isA<WrongCredentials>()));
    final first = await repo.signIn(email, temporary);
    expect(first.mustChangePassword, isTrue);

    await repo.changePassword(chosen);
    final prof = await svc.from('profiles').select('must_change_password').eq('id', id).single();
    expect(prof['must_change_password'], isFalse);
    await repo.reportDevice('strong', '0.1.0');
    final dev = await svc.from('profiles').select('biometric_mode, app_version').eq('id', id).single();
    expect(dev, {'biometric_mode': 'strong', 'app_version': '0.1.0'});

    final token = repo.refreshToken!;
    await svc.rpc('revoke_user_sessions', params: {'p_user': id});
    final fresh = AuthRepository(SupabaseClient(url, anon, authOptions: const AuthClientOptions(autoRefreshToken: false)));
    await expectLater(fresh.restore(token), throwsA(isA<SessionEnded>()));

    final second = await fresh.signIn(email, chosen);
    expect(second.mustChangePassword, isFalse);
    await svc.auth.admin.deleteUser(id);
  }, skip: skip);
}
