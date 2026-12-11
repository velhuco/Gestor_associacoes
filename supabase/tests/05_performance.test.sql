begin;
select plan(20);
select test_helpers.make_fixture();

-- value parsing
select is(parse_test_value('1:05.3', 'time'), 65.3, 'm:ss.d');
select is(parse_test_value('1:05,3', 'time'), 65.3, 'comma decimal');
select is(parse_test_value('65.3', 'time'), 65.3, 'seconds only');
select is(parse_test_value('1:02:03', 'time'), 3723::numeric, 'h:mm:ss');
select is(parse_test_value('12,5', 'distance'), 12.5, 'distance with comma');
select throws_ok($$select parse_test_value('abc', 'time')$$, 'P0001', 'Valor inválido: abc', 'invalid time');
select throws_ok($$select parse_test_value('1:75', 'time')$$, 'P0001', 'Valor inválido: 1:75', 'seconds above 59 rejected');

select test_helpers.set_mode('by_group');
-- tests catalogue
select test_helpers.login_as(test_helpers.fx('c1'));
insert into tests (id, name, segment, unit, better) values ('00000000-0000-0000-0000-0000000000f1', '50 m livres', 'natacao', 'time', 'lower');
insert into tests (id, name, segment, unit, better) values ('00000000-0000-0000-0000-0000000000f2', 'Salto', 'outro', 'distance', 'higher');
select pass('coach creates a test');
reset role; select test_helpers.login_as(test_helpers.fx('c2'));
create function pg_temp.n(sql text) returns bigint language plpgsql as $$ declare c bigint; begin execute sql; get diagnostics c = row_count; return c; end $$;
grant execute on function pg_temp.n(text) to authenticated;
select is(pg_temp.n($$update tests set description='x' where id='00000000-0000-0000-0000-0000000000f1'$$), 0::bigint, 'other coach cannot edit the test');
reset role; select test_helpers.login_as(test_helpers.fx('admin'));
select is(pg_temp.n($$update tests set description='y' where id='00000000-0000-0000-0000-0000000000f1'$$), 1::bigint, 'admin edits any test');

-- results
reset role; select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok(format($$insert into test_results(test_id, athlete_id, date, value) values ('00000000-0000-0000-0000-0000000000f1', %L, '2026-10-01', 40)$$, test_helpers.fx('a2')), '42501', null, 'by_group: no results for other group');
insert into test_results(test_id, athlete_id, date, value) values
  ('00000000-0000-0000-0000-0000000000f1', test_helpers.fx('a1'), '2026-10-01', 70),
  ('00000000-0000-0000-0000-0000000000f1', test_helpers.fx('a1'), '2026-11-01', 65),
  ('00000000-0000-0000-0000-0000000000f2', test_helpers.fx('a1'), '2026-10-01', 3.1),
  ('00000000-0000-0000-0000-0000000000f2', test_helpers.fx('a1'), '2026-11-01', 2.9);
select results_eq(format($$select best_value, latest_value from v_test_bests where athlete_id=%L and test_id='00000000-0000-0000-0000-0000000000f1'$$, test_helpers.fx('a1')),
  $$values (65::numeric, 65::numeric)$$, 'lower-is-better best is the minimum');
select results_eq(format($$select best_value, latest_value from v_test_bests where athlete_id=%L and test_id='00000000-0000-0000-0000-0000000000f2'$$, test_helpers.fx('a1')),
  $$values (3.1::numeric, 2.9::numeric)$$, 'higher-is-better best is the maximum');
reset role; select test_helpers.login_as(test_helpers.fx('c2'));
select is((select count(*) from test_results where athlete_id=test_helpers.fx('a1')), 4::bigint, 'other coach reads results');

-- delete / archive
reset role; select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok($$delete from tests where id='00000000-0000-0000-0000-0000000000f1'$$, 'P0001', 'Teste com resultados: arquivar em vez de apagar', 'test with results cannot be deleted');
update tests set archived = true where id = '00000000-0000-0000-0000-0000000000f1';
select is((select count(*) from test_results where test_id='00000000-0000-0000-0000-0000000000f1'), 2::bigint, 'archiving keeps results');

-- assessments
select throws_ok(format($$insert into assessments(athlete_id, date, segment, score) values (%L, '2026-10-01', 'natacao', 6)$$, test_helpers.fx('a1')), '23514', null, 'score above 5 rejected');
select throws_ok(format($$insert into assessments(athlete_id, date, segment, score) values (%L, '2026-10-01', 'outro', 3)$$, test_helpers.fx('a1')), '23514', null, 'segment outro rejected for assessments');

-- sessions + attendance
select throws_ok(format($$insert into sessions(group_id, starts_at, segment) values (%L, now(), 'corrida')$$, test_helpers.fx('g2')), '42501', null, 'by_group: no session for other group');
reset role; select test_helpers.set_mode('open'); select test_helpers.login_as(test_helpers.fx('c1'));
select lives_ok(format($$insert into sessions(group_id, starts_at, segment) values (%L, now(), 'corrida')$$, test_helpers.fx('g2')), 'open: session for any group');

select * from finish();
rollback;
