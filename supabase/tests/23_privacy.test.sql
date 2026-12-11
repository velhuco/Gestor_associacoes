begin;
select plan(5);
select test_helpers.make_fixture();
delete from audit_log;

-- an admin reading medical notes is always logged (the web panel relies on it)
select test_helpers.set_mode('open');
select test_helpers.login_as(test_helpers.fx('admin'));
select is(get_medical_notes(test_helpers.fx('a1')), 'asma', 'admin reads medical notes');
reset role;
select is((select count(*) from audit_log where action = 'medical_read' and details->>'athlete_id' = test_helpers.fx('a1')::text),
  1::bigint, 'admin medical read logged');

-- the change log keeps no personal data of an anonymised athlete
update athletes set phone = '912345678', notes = 'nota pessoal' where id = test_helpers.fx('a1');
insert into assessments (athlete_id, date, segment, score, comment) values (test_helpers.fx('a1'), '2026-11-01', 'natacao', 4, 'comentário pessoal');
select test_helpers.login_as(test_helpers.fx('admin'));
select anonymise_athlete(test_helpers.fx('a1'));
reset role;
select is((select count(*) from audit_log
           where details::text ~ '(Ana|912345678|nota pessoal|comentário pessoal|"111")'),
  0::bigint, 'no audit row still holds the old name, phone, notes, comment or NIF');
select ok((select count(*) from audit_log where row_id = test_helpers.fx('a1') or details->>'athlete_id' = test_helpers.fx('a1')::text) > 0,
  'the events themselves are kept (who and when)');
select is((select count(*) from audit_log where action = 'anonymise'), 1::bigint, 'anonymisation still logged');

select * from finish();
rollback;
