begin;
select plan(6);
select test_helpers.make_fixture();
select test_helpers.set_mode('by_group');
delete from audit_log;

select test_helpers.login_as(test_helpers.fx('c1'));
update athletes set notes = 'nota' where id = test_helpers.fx('a1');
update athlete_medical set medical_notes = 'asma grave' where athlete_id = test_helpers.fx('a1');
select is((select count(*) from audit_log), 0::bigint, 'coach cannot read the audit log');
select throws_ok($$insert into audit_log(action) values ('fake')$$, '42501', null, 'coach cannot write the audit log');

reset role;
select test_helpers.login_as(test_helpers.fx('admin'));
select is((select count(*) from audit_log where action='update' and table_name='athletes' and actor=test_helpers.fx('c1')), 1::bigint, 'athlete update logged with actor');
select is((select count(*) from audit_log where table_name='athlete_medical'), 1::bigint, 'medical update logged');
select ok((select bool_and(details::text not like '%asma%') from audit_log where table_name='athlete_medical'), 'medical note text never written to the log');
select lives_ok($$select log_event('export', '{"scope":"all"}')$$, 'log_event works');

select * from finish();
rollback;
