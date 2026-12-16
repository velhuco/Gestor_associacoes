-- The weekly dump's shared secret lives only in Vault; the Edge Function checks it through this RPC.
begin;
select plan(6);

select has_function('public', 'check_cron_secret', array['text']);
select ok(not has_function_privilege('authenticated', 'public.check_cron_secret(text)', 'execute'), 'not callable by users');
select ok(not has_function_privilege('anon', 'public.check_cron_secret(text)', 'execute'), 'not callable by anon');

select is(public.check_cron_secret('anything'), false, 'no secret in Vault: always false');
select vault.create_secret('s3cret-value-for-test', 'cron_secret');
select is(public.check_cron_secret('s3cret-value-for-test'), true, 'matching secret');
select is(public.check_cron_secret('wrong'), false, 'wrong secret');

select * from finish();
rollback;
