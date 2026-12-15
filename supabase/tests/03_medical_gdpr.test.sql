begin;
select plan(9);
select test_helpers.make_fixture();
delete from audit_log;

-- by_group: cross-group read is logged
select test_helpers.set_mode('by_group');
select test_helpers.login_as(test_helpers.fx('c2'));
select is(get_medical_notes(test_helpers.fx('a1')), 'asma', 'other-group coach can read medical notes');
reset role;
select is((select count(*) from audit_log where action='medical_read'), 1::bigint, 'cross-group read logged');
select test_helpers.login_as(test_helpers.fx('c1'));
select is(get_medical_notes(test_helpers.fx('a1')), 'asma', 'own coach reads notes');
reset role;
select is((select count(*) from audit_log where action='medical_read'), 2::bigint, 'own-group read logged too');

-- open mode: logged as well (every read is)
select test_helpers.set_mode('open');
select test_helpers.login_as(test_helpers.fx('c2'));
select is(get_medical_notes(test_helpers.fx('a1')), 'asma', 'open mode read');
reset role;
select is((select count(*) from audit_log where action='medical_read'), 3::bigint, 'open mode read logged');

-- anonymisation
select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok(format($$select anonymise_athlete(%L)$$, test_helpers.fx('a1')), 'P0001', 'Apenas o administrador', 'coach cannot anonymise');
reset role;
select test_helpers.login_as(test_helpers.fx('admin'));
select anonymise_athlete(test_helpers.fx('a1'));
reset role;
select results_eq(
  format($$select first_name, extract(year from date_of_birth)::int, (select count(*) from athlete_private where athlete_id=%1$L)::int, (select count(*) from athlete_medical where athlete_id=%1$L)::int from athletes where id=%1$L$$, test_helpers.fx('a1')),
  $$values ('Anonimizado'::text, 2015, 0, 0)$$, 'anonymised: name replaced, birth year kept, private+medical removed');
select is((select count(*) from audit_log where action='anonymise'), 1::bigint, 'anonymisation logged');

select * from finish();
rollback;
