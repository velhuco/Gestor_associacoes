begin;
select plan(14);
select test_helpers.make_fixture();
-- model
select lives_ok($$ insert into athletes (first_name, last_name, date_of_birth, in_school, is_member)
                   values ('Adulto', 'Sócio', '1970-05-01', false, true) $$, 'sócio without school needs no group');
select is((select group_id from athletes where last_name = 'Sócio'), null, 'non-school member has no group');
update athletes set in_school = false where id = test_helpers.fx('a1');
select is((select group_id from athletes where id = test_helpers.fx('a1')), null, 'leaving the school clears the group');
select test_helpers.set_mode('by_group');
select throws_ok($$ insert into athletes (first_name, last_name, in_school) values ('Sem', 'Grupo', true) $$,
  '23514', null, 'school athlete still needs a group (by_group)');
select test_helpers.set_mode('open');
-- import: full name split, school derived from age, postcode, member flag
select test_helpers.login_as(test_helpers.fx('admin'));
create temp table p as select * from import_preview('athletes', $$[
  {"full_name": "Maria Amaral Rebelo", "date_of_birth": "2016-04-02", "sex": "F", "phone": "912345678", "postal_code": "3500123", "parish": "Viseu", "municipality": "Viseu", "district": "Viseu"},
  {"full_name": "José Adulto Silva", "date_of_birth": "1970-01-01", "sex": "M"},
  {"full_name": "Só", "date_of_birth": "2015-01-01"}
]$$::jsonb, null);
select is((select status from p where row_no = 1), 'novo', 'kid row ok');
select isnt((select group_id from p where row_no = 1), null, 'kid placed in a group');
select is((select status from p where row_no = 2), 'novo', 'adult row ok without group');
select is((select group_id from p where row_no = 2), null, 'adult gets no group');
select is((select status from p where row_no = 3), 'erro', 'single-word name is an error');
select lives_ok($q$ select import_commit('athletes', $j$[
  {"full_name": "Maria Amaral Rebelo", "date_of_birth": "2016-04-02", "sex": "F", "phone": "912345678", "postal_code": "3500123", "parish": "Viseu"},
  {"full_name": "José Adulto Silva", "date_of_birth": "1970-01-01", "sex": "M"}
]$j$::jsonb, null) $q$, 'commit');
select results_eq($$ select first_name, last_name, in_school, is_member from athletes where last_name in ('Amaral Rebelo', 'Adulto Silva') order by first_name $$,
  $$ values ('José'::text, 'Adulto Silva'::text, false, true), ('Maria', 'Amaral Rebelo', true, false) $$, 'split names and flags');
select is((select postal_code from athlete_private ap join athletes a on a.id = ap.athlete_id where a.last_name = 'Amaral Rebelo'), '3500-123', 'postcode normalised');
select is((select parish from athlete_private ap join athletes a on a.id = ap.athlete_id where a.last_name = 'Amaral Rebelo'), 'Viseu', 'parish stored');
select ok((select count(*) from import_header_aliases() where alias in ('nome', 'telemovel', 'codigo_postal', 'ctt_freguesia')) = 4, 'club file headers have aliases');
select * from finish();
rollback;
