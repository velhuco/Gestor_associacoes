begin;
select plan(4);
select test_helpers.make_fixture();
-- GoTrue writes app_metadata after insert: role must follow
create temp table _u as select test_helpers.create_user('late@test.local', 'coach') as id;
update auth.users set raw_app_meta_data = raw_app_meta_data || '{"role":"admin"}' where id = (select id from _u);
select is((select role::text from profiles where id = (select id from _u)), 'admin', 'role synced from app_metadata');
select lives_ok($$ select log_event('x', jsonb_build_object('actor', test_helpers.fx('admin'))) $$, 'service log_event with actor');
select is((select actor from audit_log where action = 'x'), test_helpers.fx('admin'), 'actor taken from details when no auth.uid()');
select test_helpers.login_as(test_helpers.fx('admin'));
select throws_ok($$ select revoke_user_sessions(gen_random_uuid()) $$, '42501', null, 'authenticated cannot revoke sessions');
select * from finish();
rollback;
