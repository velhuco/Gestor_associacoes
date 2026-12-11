begin;
select plan(7);
select test_helpers.make_fixture();
delete from group_age_rules;
insert into group_age_rules values (test_helpers.fx('g1'), int4range(6, 9));

select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok($$select set_age_rules('[]')$$, 'P0001', 'Apenas o administrador', 'coach cannot set age rules');
reset role;

select test_helpers.login_as(test_helpers.fx('admin'), 'aal1');
select throws_ok($$select set_age_rules('[]')$$, 'P0001', 'Apenas o administrador', 'admin without 2FA cannot set age rules');
reset role;

select test_helpers.login_as(test_helpers.fx('admin'));
select is(set_age_rules(jsonb_build_array(
  jsonb_build_object('group_id', test_helpers.fx('g1'), 'min', 6, 'max', 8),
  jsonb_build_object('group_id', test_helpers.fx('g2'), 'min', 9, 'max', 11))), 2, 'admin replaces the rules');
reset role;
select results_eq($$select ages from group_age_rules where group_id in (test_helpers.fx('g1'), test_helpers.fx('g2')) order by lower(ages)$$,
  $$values (int4range(6, 9)), (int4range(9, 12))$$, 'max is inclusive');

select test_helpers.login_as(test_helpers.fx('admin'));
select throws_ok(format($$select set_age_rules(%L)$$, jsonb_build_array(
  jsonb_build_object('group_id', test_helpers.fx('g1'), 'min', 6, 'max', 10),
  jsonb_build_object('group_id', test_helpers.fx('g2'), 'min', 9, 'max', 11))), '23P01', null, 'overlapping ranges rejected');
select throws_ok(format($$select set_age_rules(%L)$$, jsonb_build_array(
  jsonb_build_object('group_id', test_helpers.fx('g1'), 'min', 9, 'max', 6))), 'P0001', null, 'max below min rejected');
reset role;
select is((select count(*) from group_age_rules where group_id in (test_helpers.fx('g1'), test_helpers.fx('g2'))), 2::bigint,
  'a rejected save leaves the previous rules');

select * from finish();
rollback;
