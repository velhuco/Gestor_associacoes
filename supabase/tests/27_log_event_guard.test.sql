begin;
select plan(4);
select test_helpers.make_fixture();

-- An account with no access (e.g. created by public sign-up) must not be able to write to the change log.
insert into auth.users (id, instance_id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values ('00000000-0000-0000-0000-00000000bad2', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'intruso2@example.com', '{"provider":"email","providers":["email"]}', '{}', now(), now());

select test_helpers.login_as('00000000-0000-0000-0000-00000000bad2', 'aal1');
select throws_ok($$ select log_event('export', '{"scope":"all"}') $$, '42501', null, 'an account without access cannot write to the log');
reset role;
select is((select count(*) from audit_log where actor = '00000000-0000-0000-0000-00000000bad2'), 0::bigint, 'nothing was written');

select test_helpers.login_as(test_helpers.fx('c1'), 'aal1');
select lives_ok($$ select log_event('export', '{"scope":"group"}') $$, 'an active coach can still log');
reset role;

-- Edge Functions use the service role (no auth.uid()) and pass the acting admin.
select set_config('t.admin', test_helpers.fx('admin')::text, true);
set local role service_role;
select lives_ok($$ select log_event('x', jsonb_build_object('actor', current_setting('t.admin'))) $$, 'the service role can still log');
reset role;

select * from finish();
rollback;
