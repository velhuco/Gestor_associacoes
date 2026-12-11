begin;
select plan(18);
select test_helpers.make_fixture();
delete from audit_log; -- counts below are of this test's own events (the local log may hold earlier imports)
select test_helpers.set_mode('by_group');
delete from group_age_rules;
insert into group_age_rules values (test_helpers.fx('g1'), int4range(6, 12));
insert into athletes (id, first_name, last_name, date_of_birth, group_id, phone)
  values ('00000000-0000-0000-0000-0000000000b1', 'João', 'Silva', '2015-03-05', test_helpers.fx('g1'), '911111111');

-- date parsing
select is(parse_pt_date('05/03/2015'), '2015-03-05'::date, 'dd/mm/yyyy is day first');
select is(parse_pt_date('2015-03-05'), '2015-03-05'::date, 'ISO date');
select is(parse_pt_date('42063'), '2015-02-28'::date, 'Excel serial number');
select is(parse_pt_date(''), null::date, 'empty is null');
select throws_ok($$select parse_pt_date('31/02/2015')$$, 'P0001', 'Data inválida: 31/02/2015', 'impossible date rejected');

select ok((select count(*) from import_columns('athletes') where key='first_name' and header_pt='Nome') = 1, 'import_columns defines Nome');

select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok($$select * from import_preview('athletes', '[]')$$, 'P0001', 'Apenas o administrador', 'coach cannot import');
reset role;
select test_helpers.login_as(test_helpers.fx('admin'));

-- accents, case, spaces
select results_eq($$select status, athlete_id from import_preview('athletes', '[{"first_name":" joao ","last_name":"SILVA","date_of_birth":"05/03/2015"}]')$$,
  $$values ('atualizar'::text, '00000000-0000-0000-0000-0000000000b1'::uuid)$$, 'matches ignoring accents, case and spaces');
-- duplicate in file
select results_eq($$select status, messages[1] from import_preview('athletes', '[{"first_name":"Rita","last_name":"Nova","date_of_birth":"01/01/2016"},{"first_name":"rita","last_name":"nova","date_of_birth":"2016-01-01"}]') order by row_no$$,
  $$values ('novo'::text, null::text), ('erro'::text, 'Duplicado no ficheiro (linha 1)'::text)$$, 'duplicate in file');
-- no group, no rule
select results_eq($$select status, messages[1] from import_preview('athletes', '[{"first_name":"Jovem","last_name":"Atleta","date_of_birth":"2010-01-01"}]')$$,
  $$values ('erro'::text, 'Sem grupo: indicar Grupo ou data de nascimento'::text)$$, 'row without group and no rule is error (by_group)');
-- group priority: column beats group list
select is((select group_id from import_preview('athletes',
  format('[{"first_name":"Gil","last_name":"Prio","date_of_birth":"2016-01-01","group_name":"%s"}]', 'G2')::jsonb,
  '[{"first_name":"Gil","last_name":"Prio","date_of_birth":"2016-01-01","group_name":"G1"}]')), test_helpers.fx('g2'), 'Grupo column beats group list');
select results_eq($$select status, messages[1] from import_preview('athletes', '[{"first_name":"Ze","last_name":"X","group_name":"Marte"}]')$$,
  $$values ('erro'::text, 'Grupo desconhecido: Marte'::text)$$, 'unknown group');

-- commit refused when any error
select throws_ok($$select import_commit('athletes', '[{"first_name":"Ok","last_name":"Um","date_of_birth":"2016-01-01"},{"first_name":"","last_name":"Sem"}]')$$,
  'P0001', 'Importação recusada: 1 linhas com erro', 'commit with errors refused');
reset role;
select is((select count(*) from athletes where first_name='Ok'), 0::bigint, 'nothing written');

-- clean commit
select test_helpers.login_as(test_helpers.fx('admin'));
select is(import_commit('athletes',
  '[{"first_name":"Ok","last_name":"Um","date_of_birth":"2016-01-01","nif":"123","medical_notes":"alergia"},
    {"first_name":"Ok","last_name":"Dois","date_of_birth":"2017-01-01"},
    {"first_name":"João","last_name":"Silva","date_of_birth":"05/03/2015","phone":"","notes":"atualizado"}]',
  '[{"first_name":"Ok","last_name":"Dois","date_of_birth":"2017-01-01","group_name":"G2","exception_kind":"keep"}]'),
  '{"inserted":2,"updated":1}'::jsonb, 'clean commit counts');
reset role;
select results_eq($$select a.phone, a.notes from athletes a where a.id='00000000-0000-0000-0000-0000000000b1'$$,
  $$values ('911111111'::text, 'atualizado'::text)$$, 'empty value keeps existing data');
select results_eq($$select p.nif, m.medical_notes, (select count(*) from group_exceptions e join athletes b on b.id=e.athlete_id where b.last_name='Dois' and e.reason='importado' and e.active)::int, (select count(*) from audit_log where action='import')::int
  from athletes a join athlete_private p on p.athlete_id=a.id join athlete_medical m on m.athlete_id=a.id where a.last_name='Um' and a.first_name='Ok'$$,
  $$values ('123'::text, 'alergia'::text, 1, 1)$$, 'private, medical, imported exception and log written');

reset role; select test_helpers.set_mode('open'); select test_helpers.login_as(test_helpers.fx('admin'));
select results_eq($$select status, group_id from import_preview('athletes', '[{"first_name":"Jovem","last_name":"Atleta","date_of_birth":"2010-01-01"}]')$$,
  $$select 'novo'::text, default_group_id from club_settings$$, 'open mode: no group → default group');
select * from finish();
rollback;
