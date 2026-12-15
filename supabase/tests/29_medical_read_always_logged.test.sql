begin;
select plan(2);
select test_helpers.make_fixture();
delete from audit_log;

-- Coaches can now open the web panel: every read of medical notes is logged, whoever reads them.
select test_helpers.set_mode('open');
select test_helpers.login_as(test_helpers.fx('c1'));
select is(get_medical_notes(test_helpers.fx('a1')), 'asma', 'a coach reads the medical notes');
reset role;
select is((select count(*) from audit_log where action = 'medical_read' and details->>'athlete_id' = test_helpers.fx('a1')::text
  and actor = test_helpers.fx('c1')), 1::bigint, 'the read is logged with the coach as actor');

select * from finish();
rollback;
