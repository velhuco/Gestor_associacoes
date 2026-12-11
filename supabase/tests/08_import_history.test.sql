begin;
select plan(12);
select test_helpers.make_fixture();
select test_helpers.login_as(test_helpers.fx('admin'));

-- unknown athlete
select results_eq($$select status, messages[1] from import_preview('test_results', '[{"first_name":"Ninguém","last_name":"X","date_of_birth":"01/01/2010","test_name":"50 m livres","segment":"natação","unit":"time","date":"01/10/2026","value":"40.1"}]')$$,
  $$values ('erro'::text, 'Atleta não encontrado'::text)$$, 'unknown athlete is an error');

-- test results: new test created once, results stored in seconds
select is(import_commit('test_results', '[
  {"first_name":"ana","last_name":"um","date_of_birth":"05/03/2015","test_name":"50 m Livres","segment":"Natação","unit":"tempo","better":"menor","date":"01/10/2026","value":"0:45,2"},
  {"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","test_name":"50 m livres","date":"01/11/2026","value":"44.0"}]'),
  '{"inserted":2,"tests_created":1}'::jsonb, 'two results, one new test');
reset role;
select results_eq($$select t.unit::text, t.better::text, t.segment::text, count(r.*)::int, min(r.value) from tests t join test_results r on r.test_id=t.id where norm_name(t.name)='50 m livres' group by 1,2,3$$,
  $$values ('time'::text, 'lower'::text, 'natacao'::text, 2, 44.0::numeric)$$, 'test fields mapped from Portuguese, values in seconds');
select test_helpers.login_as(test_helpers.fx('admin'));
select results_eq($$select status, messages[1] from import_preview('test_results', '[{"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","test_name":"Teste Novo","date":"01/11/2026","value":"3"}]')$$,
  $$values ('erro'::text, 'Unidade em falta para teste novo: Teste Novo'::text)$$, 'new test needs a unit');

-- race results
select is(import_commit('race_results', '[{"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","date":"12/04/2026","event_name":"Triatlo Jovem Viseu","overall_time":"1:05:00","swim":"5:10","position_overall":"3"}]'),
  '{"inserted":1}'::jsonb, 'race result imported');
reset role;
select results_eq($$select overall_seconds, swim_seconds, position_overall from race_results where event_name='Triatlo Jovem Viseu'$$,
  $$values (3900::numeric, 310::numeric, 3)$$, 'race times parsed');
select test_helpers.login_as(test_helpers.fx('admin'));
select results_eq($$select status, messages[1] from import_preview('race_results', '[{"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","date":"12/04/2026"}]')$$,
  $$values ('erro'::text, 'Prova em falta'::text)$$, 'race needs an event name');

-- attendance: one session per (group, date, segment)
select is(import_commit('attendance', format('[
  {"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","session_date":"07/10/2026","segment":"natação","status":"presente"},
  {"first_name":"Bruno","last_name":"Dois","date_of_birth":"2012-07-01","session_date":"07/10/2026","segment":"natação","status":"falta","group_name":"%s"}]', 'G1')::jsonb),
  '{"inserted":2,"sessions_created":1}'::jsonb, 'two attendance rows, one session');
reset role;
select results_eq($$select a.status::text from attendance a join athletes b on b.id=a.athlete_id order by b.first_name$$,
  $$values ('present'::text), ('absent'::text)$$, 'attendance status mapped from Portuguese');

-- assessments
select test_helpers.login_as(test_helpers.fx('admin'));
select results_eq($$select status, messages[1] from import_preview('assessments', '[{"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","date":"01/10/2026","segment":"corrida","score":"7"}]')$$,
  $$values ('erro'::text, 'Avaliação inválida (1–5): 7'::text)$$, 'score 7 rejected');

-- any error → nothing written
select throws_ok($$select import_commit('assessments', '[{"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","date":"01/10/2026","segment":"corrida","score":"4"},{"first_name":"Ana","last_name":"Um","date_of_birth":"2015-03-05","date":"01/10/2026","segment":"corrida","score":"9"}]')$$,
  'P0001', 'Importação recusada: 1 linhas com erro', 'commit with an error refused');
reset role;
select is((select count(*) from assessments), 0::bigint, 'nothing written');

select * from finish();
rollback;
