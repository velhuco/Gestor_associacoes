begin;
select plan(14);
select test_helpers.make_fixture();
select test_helpers.set_mode('by_group');
select test_helpers.login_as(test_helpers.fx('c1'));
select lives_ok($$ insert into body_measurements (athlete_id, date, weight_kg, height_cm, sitting_height_cm)
                   values (test_helpers.fx('a1'), '2026-12-01', 40, 150, 78) $$, 'coach records own athlete');
select throws_ok($$ insert into body_measurements (athlete_id, date, weight_kg) values (test_helpers.fx('a2'), '2026-12-01', 40) $$,
  '42501', null, 'by_group: not another group');
select throws_ok($$ insert into body_measurements (athlete_id, date, height_cm, sitting_height_cm) values (test_helpers.fx('a1'), '2026-12-02', 150, 160) $$,
  '23514', null, 'sitting height must be below height');
select throws_ok($$ insert into body_measurements (athlete_id, date) values (test_helpers.fx('a1'), '2026-12-03') $$,
  '23514', null, 'at least one value');
select results_eq($$ select imc, indice_cormico, indice_esquelico, perna_altura, leg_length_effective, alavanca
                     from v_body_measurements where athlete_id = test_helpers.fx('a1') $$,
  $$ values (17.8::numeric, 52.0::numeric, 92.3::numeric, 0.48::numeric, 72.0::numeric, 92.3::numeric) $$, 'derived indices (alavanca = esquélico by default)');
reset role;
update club_settings set alavanca_formula = 'perna_altura';
select test_helpers.login_as(test_helpers.fx('c1'));
select is((select alavanca from v_body_measurements where athlete_id = test_helpers.fx('a1')), 0.48::numeric, 'alavanca = perna/altura when configured');
reset role;
update club_settings set alavanca_formula = 'manual';
update body_measurements set alavanca_manual = 1.23 where athlete_id = test_helpers.fx('a1');
select test_helpers.login_as(test_helpers.fx('c1'));
select is((select alavanca from v_body_measurements where athlete_id = test_helpers.fx('a1')), 1.23::numeric, 'alavanca typed in when manual');
select is((select leg_length_effective from v_body_measurements where athlete_id = test_helpers.fx('a1')), 72.0::numeric, 'leg derived from height − sitting');
reset role;
update body_measurements set leg_length_cm = 75 where athlete_id = test_helpers.fx('a1');
select test_helpers.login_as(test_helpers.fx('c2'));
select is((select leg_length_effective from v_body_measurements where athlete_id = test_helpers.fx('a1')), 75::numeric, 'measured leg wins; other coach can read');
update club_settings set alavanca_formula = 'esquelico';
select is((select alavanca_formula from club_settings), 'manual', 'coach cannot change setting');
reset role;
select throws_ok($$ update club_settings set alavanca_formula = 'outra' $$, '23514', null, 'only known formulas');
select is((select count(*)::int from audit_log where table_name = 'body_measurements'
             and row_id in (select id from body_measurements where athlete_id = test_helpers.fx('a1'))), 3, 'changes audited');
-- attendance: "prova"
select lives_ok($$ with s as (insert into sessions (group_id, starts_at, segment) values (test_helpers.fx('g1'), now(), 'corrida') returning id)
  insert into attendance (session_id, athlete_id, status) select s.id, test_helpers.fx('a1'), 'race' from s $$, 'attendance status race (prova)');
select test_helpers.login_as(test_helpers.fx('admin'));
select is((select messages from import_preview('attendance', '[{"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","session_date":"2026-12-01","group_name":"G1","segment":"Corrida","status":"Prova"}]'::jsonb, null)),
  null::text[], 'import maps "Prova" to race');
select * from finish();
rollback;
