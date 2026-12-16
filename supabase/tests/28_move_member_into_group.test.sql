begin;
select plan(4);
select test_helpers.make_fixture();
select test_helpers.set_mode('open');

-- A club member who is not in the school ("só sócio") has no group.
insert into athletes (id, first_name, last_name, date_of_birth, in_school, is_member)
values ('00000000-0000-0000-0000-0000000050c1', 'Sócio', 'Só', '1980-01-01', false, true);

select test_helpers.login_as(test_helpers.fx('admin'));
select lives_ok($$ select move_athlete('00000000-0000-0000-0000-0000000050c1', test_helpers.fx('g1'), 'Passa a treinar') $$,
  'the admin can put a member-only athlete into a group');
reset role;
select is((select group_id from athletes where id = '00000000-0000-0000-0000-0000000050c1'), test_helpers.fx('g1'), 'the group is saved');
select is((select in_school from athletes where id = '00000000-0000-0000-0000-0000000050c1'), true, 'joining a group puts them in the school');
select is((select is_member from athletes where id = '00000000-0000-0000-0000-0000000050c1'), true, 'they stay a club member');

select * from finish();
rollback;
