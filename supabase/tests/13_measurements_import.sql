begin;
select plan(10);
select test_helpers.make_fixture();
select lives_ok($$ insert into tests (name, segment, unit, better) values ('CMJ-t', 'outro', 'cm', 'higher'), ('Assimetria-t', 'outro', 'percent', 'lower') $$, 'units cm and percent');
select test_helpers.login_as(test_helpers.fx('admin'));
select ok((select count(*) from import_columns('body_measurements') where key in ('date','weight_kg','height_cm','leg_length_cm','sitting_height_cm','alavanca_manual')) = 6, 'Medições columns');
create temp table p as select * from import_preview('body_measurements', $$[
  {"first_name":"Ana","last_name":"Um","date_of_birth":"05/03/2015","date":"01/12/2026","weight_kg":"40,5","height_cm":"150","sitting_height_cm":"78"},
  {"first_name":"Ana","last_name":"Um","date_of_birth":"05/03/2015","date":"02/12/2026","weight_kg":"quarenta"},
  {"first_name":"Ana","last_name":"Um","date_of_birth":"05/03/2015","date":"03/12/2026"},
  {"first_name":"Zé","last_name":"Ninguém","date":"01/12/2026","weight_kg":"30"}
]$$::jsonb, null);
select is((select status from p where row_no = 1), 'novo', 'valid row');
select ok((select messages from p where row_no = 2) @> array['Valor inválido: quarenta'], 'bad number reported');
select ok((select messages from p where row_no = 3) @> array['Sem medições'], 'row without values reported');
select ok((select messages from p where row_no = 4) @> array['Atleta não encontrado'], 'unknown athlete');
select is(import_commit('body_measurements', $$[{"first_name":"Ana","last_name":"Um","date_of_birth":"05/03/2015","date":"01/12/2026","weight_kg":"40,5","height_cm":"150","sitting_height_cm":"78"}]$$::jsonb)->>'inserted', '1', 'commit');
select is((select imc from v_body_measurements where athlete_id = test_helpers.fx('a1')), 18.0::numeric, 'imc from imported values');
select import_commit('body_measurements', $$[{"first_name":"Ana","last_name":"Um","date_of_birth":"05/03/2015","date":"01/12/2026","leg_length_cm":"74"}]$$::jsonb);
select results_eq($$ select weight_kg, leg_length_cm from body_measurements where athlete_id = test_helpers.fx('a1') $$,
  $$ values (40.50::numeric(5,2), 74.0::numeric(5,1)) $$, 're-import same day fills in, keeps other values');
reset role;
select is((select clean->>'unit' from import_history_rows('test_results', '[{"first_name":"Ana","last_name":"Um","date_of_birth":"05/03/2015","test_name":"CMJ novo","segment":"Outro","unit":"cm","better":"maior","date":"01/12/2026","value":"25,5"}]'::jsonb)), 'cm', 'import recognises cm unit');
select * from finish();
rollback;
