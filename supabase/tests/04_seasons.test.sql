begin;
select plan(14);
select test_helpers.make_fixture();
delete from group_age_rules;
insert into group_age_rules values (test_helpers.fx('g1'), int4range(6, 9)), (test_helpers.fx('g2'), int4range(9, 12));
insert into test_helpers.fixture select 's', id from seasons where name = '2026/27';
-- athletes: m = age 9 in G1 (should move), k = age 9 in G1 with exception, n = age 15 (no rule), s = age 7 in G1 (stays)
insert into athletes (id, first_name, last_name, date_of_birth, group_id) values
  ('00000000-0000-0000-0000-0000000000a1', 'Mia', 'Move', '2017-05-01', test_helpers.fx('g1')),
  ('00000000-0000-0000-0000-0000000000a2', 'Kai', 'Keep', '2017-06-01', test_helpers.fx('g1')),
  ('00000000-0000-0000-0000-0000000000a3', 'Noa', 'NoRule', '2011-01-01', test_helpers.fx('g1')),
  ('00000000-0000-0000-0000-0000000000a4', 'Sol', 'Stay', '2019-01-01', test_helpers.fx('g1'));
insert into group_exceptions (athlete_id, kind, reason) values ('00000000-0000-0000-0000-0000000000a2', 'keep', 'ainda não está preparado');

select is(age_in_season('2018-12-31', 2026), 8, 'age reached in reference year');
select throws_ok($$insert into group_age_rules select id, int4range(8,10) from groups where name='Formação'$$, '23P01', null, 'overlapping age rules rejected');

select test_helpers.set_mode('by_group');
select test_helpers.login_as(test_helpers.fx('admin'));
create temp table pv as select * from season_change_preview(test_helpers.fx('s'));
select results_eq($$select kind, proposed_group_id from pv where athlete_id='00000000-0000-0000-0000-0000000000a1'$$,
  format($$values ('move'::text, %L::uuid)$$, test_helpers.fx('g2')), 'age 9 in G1 → move to G2');
select results_eq($$select kind, exception_reason from pv where athlete_id='00000000-0000-0000-0000-0000000000a2'$$,
  $$values ('exception'::text, 'ainda não está preparado'::text)$$, 'exception listed for review with reason');
select results_eq($$select kind, proposed_group_id from pv where athlete_id='00000000-0000-0000-0000-0000000000a3'$$,
  $$values ('no_rule'::text, null::uuid)$$, 'no_rule: never proposed a group');
select is((select count(*) from pv where athlete_id='00000000-0000-0000-0000-0000000000a4'), 0::bigint, 'athlete already in right group omitted');

-- apply
reset role;
select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok(format($$select apply_season_change(%L, '[]', '[]')$$, test_helpers.fx('s')), 'P0001', 'Apenas o administrador', 'coach cannot apply');
reset role;
select test_helpers.login_as(test_helpers.fx('admin'));
select throws_ok(format($$select apply_season_change(%L, %L, %L)$$, test_helpers.fx('s'),
  jsonb_build_array(jsonb_build_object('athlete_id','00000000-0000-0000-0000-0000000000a1','group_id',test_helpers.fx('g2'))),
  '[{"athlete_id":"00000000-0000-0000-0000-0000000000a3","kind":"keep","reason":"  "}]'), 'P0001', 'Motivo obrigatório', 'blank reason rejected');
reset role;
select is((select group_id from athletes where id='00000000-0000-0000-0000-0000000000a1'), test_helpers.fx('g1'), 'failed apply moved nothing (atomic)');
select test_helpers.login_as(test_helpers.fx('admin'));
select is(apply_season_change(test_helpers.fx('s'),
  jsonb_build_array(jsonb_build_object('athlete_id','00000000-0000-0000-0000-0000000000a1','group_id',test_helpers.fx('g2'))),
  '[{"athlete_id":"00000000-0000-0000-0000-0000000000a3","kind":"keep","reason":"fica na Formação"}]'), 1, 'apply returns number moved');
reset role;
select is((select group_id from athletes where id='00000000-0000-0000-0000-0000000000a1'), test_helpers.fx('g2'), 'athlete moved');
select is((select count(*) from group_exceptions where athlete_id='00000000-0000-0000-0000-0000000000a3' and active), 1::bigint, 'new exception created');
select is((select count(*) from audit_log where action='season_change'), 1::bigint, 'season change logged');

-- open mode: feature off
select test_helpers.set_mode('open');
select test_helpers.login_as(test_helpers.fx('admin'));
select throws_ok(format($$select * from season_change_preview(%L)$$, test_helpers.fx('s')), 'P0001', 'Mudança de época desativada (modo aberto)', 'open mode: season change off');

select * from finish();
rollback;
