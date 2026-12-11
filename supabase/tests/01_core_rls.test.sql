begin;
select plan(30);
select test_helpers.make_fixture();
create function pg_temp.n(sql text) returns bigint language plpgsql as $$
declare c bigint; begin execute sql; get diagnostics c = row_count; return c; end $$;
grant execute on function pg_temp.n(text) to authenticated, anon;

-- ================= OPEN mode (Triatlo Viseu) =================
select test_helpers.set_mode('open');
select test_helpers.login_as(test_helpers.fx('c1'));
select is((select count(*) from athletes where id in (test_helpers.fx('a1'), test_helpers.fx('a2'))), 2::bigint, 'open: coach reads all athletes');
select is(pg_temp.n(format($$update athletes set notes='x' where id=%L$$, test_helpers.fx('a2'))), 1::bigint, 'open: coach edits other group athlete');
select is((select nif from athlete_private where athlete_id=test_helpers.fx('a2')), '222', 'open: coach reads other group private data');
select is((select medical_notes from athlete_medical where athlete_id=test_helpers.fx('a2')), 'diabetes', 'open: coach reads other group medical table');
select lives_ok(format($$insert into athletes(first_name,last_name,group_id) values ('X','Y',%L)$$, test_helpers.fx('g2')), 'open: coach inserts into other group');
select lives_ok(format($$update athletes set group_id=%L where id=%L$$, test_helpers.fx('g2'), test_helpers.fx('a1')), 'open: coach changes group');
select lives_ok($$insert into athletes(first_name,last_name) values ('Sem','Grupo')$$, 'open: insert without group');
select isnt((select group_id from athletes where first_name='Sem'), null, 'open: default group applied');
select is(pg_temp.n(format($$delete from athletes where id=%L$$, test_helpers.fx('a1'))), 0::bigint, 'open: coach cannot delete');
select is(pg_temp.n($$update club_settings set club_name='Hack'$$), 0::bigint, 'open: coach cannot change settings');

-- ================= BY_GROUP mode =================
reset role;
update athletes set group_id = test_helpers.fx('g1') where id = test_helpers.fx('a1');
select test_helpers.set_mode('by_group');
select test_helpers.login_as(test_helpers.fx('c1'));
select is((select count(*) from athletes where id in (test_helpers.fx('a1'), test_helpers.fx('a2'))), 2::bigint, 'by_group: coach reads all athletes');
select is(pg_temp.n(format($$update athletes set notes='x' where id=%L$$, test_helpers.fx('a2'))), 0::bigint, 'by_group: coach cannot edit other group');
select is(pg_temp.n(format($$update athletes set notes='y' where id=%L$$, test_helpers.fx('a1'))), 1::bigint, 'by_group: coach edits own group');
select is((select count(*) from athlete_private where athlete_id in (test_helpers.fx('a1'), test_helpers.fx('a2'))), 1::bigint, 'by_group: private data of own group only');
select is((select count(*) from athlete_private where athlete_id=test_helpers.fx('a2')), 0::bigint, 'by_group: other group NIF hidden');
select is((select count(*) from athlete_medical where athlete_id=test_helpers.fx('a2')), 0::bigint, 'by_group: other group medical table hidden');
select throws_ok(format($$insert into athletes(first_name,last_name,group_id) values ('X','Y',%L)$$, test_helpers.fx('g2')), '42501', null, 'by_group: coach cannot insert into other group');
select lives_ok(format($$insert into athletes(first_name,last_name,group_id) values ('X','Z',%L)$$, test_helpers.fx('g1')), 'by_group: coach inserts into own group');
select throws_ok(format($$update athletes set group_id=%L where id=%L$$, test_helpers.fx('g2'), test_helpers.fx('a1')), 'P0001', 'Só o administrador pode mudar o grupo', 'by_group: coach cannot change group');
reset role;
insert into coach_groups (coach_id, group_id) values (test_helpers.fx('c1'), test_helpers.fx('g2'));
select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok(format($$update athletes set group_id=%L where id=%L$$, test_helpers.fx('g2'), test_helpers.fx('a1')), 'P0001', 'Só o administrador pode mudar o grupo', 'by_group: not even between own groups');
select is(pg_temp.n(format($$delete from athletes where id=%L$$, test_helpers.fx('a1'))), 0::bigint, 'by_group: coach cannot delete');
reset role;
delete from coach_groups where coach_id = test_helpers.fx('c1') and group_id = test_helpers.fx('g2');

-- admin with TOTP (aal2)
select test_helpers.login_as(test_helpers.fx('admin'));
select is(pg_temp.n(format($$update athletes set notes='a' where id=%L$$, test_helpers.fx('a2'))), 1::bigint, 'admin edits any athlete');
select lives_ok(format($$update athletes set group_id=%L where id=%L$$, test_helpers.fx('g2'), test_helpers.fx('a1')), 'admin moves athlete');
select is(pg_temp.n($$update club_settings set club_name='Triatlo Viseu'$$), 1::bigint, 'admin updates settings');
select throws_ok($$update club_settings set edition='pro'$$, 'P0001', 'Edição só alterável pelo fornecedor', 'admin cannot change edition');

-- admin with password only (aal1)
reset role;
select test_helpers.login_as(test_helpers.fx('admin'), 'aal1');
select is(pg_temp.n(format($$update athletes set notes='b' where id=%L$$, test_helpers.fx('a2'))), 0::bigint, 'aal1 admin is not admin');
select is(pg_temp.n(format($$update athletes set group_id=%L where id=%L$$, test_helpers.fx('g1'), test_helpers.fx('a1'))), 0::bigint, 'aal1 admin cannot move');

-- anon and inactive coach
reset role;
select test_helpers.logout();
select throws_ok($$select count(*) from athletes$$, '42501', null, 'anon refused on athletes');
select throws_ok($$select count(*) from groups$$, '42501', null, 'anon refused on groups');
reset role;
update profiles set active = false where id = test_helpers.fx('c2');
select test_helpers.login_as(test_helpers.fx('c2'));
select is((select count(*) from athletes), 0::bigint, 'inactive coach sees nothing');

select * from finish();
rollback;
