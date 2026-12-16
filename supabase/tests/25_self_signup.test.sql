begin;
select plan(7);
select test_helpers.make_fixture();
select test_helpers.set_mode('open');

-- A self-registered account (public sign-up): no role in app_metadata, which only the service role can set.
-- It tries to claim admin through user_metadata, which anyone can set at sign-up.
insert into auth.users (id, instance_id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values ('00000000-0000-0000-0000-00000000bad1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'intruso@example.com', '{"provider":"email","providers":["email"]}', '{"role":"admin","full_name":"Intruso"}', now(), now());

select is((select active from profiles where id = '00000000-0000-0000-0000-00000000bad1'), false,
  'a self-registered account starts inactive');
select is((select role::text from profiles where id = '00000000-0000-0000-0000-00000000bad1'), 'coach',
  'user_metadata cannot make it admin');

select test_helpers.login_as('00000000-0000-0000-0000-00000000bad1', 'aal1');
select is((select count(*) from athletes), 0::bigint, 'it sees no athletes');
select is((select count(*) from athlete_private), 0::bigint, 'it sees no private data');
select is((select count(*) from athlete_medical), 0::bigint, 'it sees no medical data');
reset role;

-- Accounts made by the admin (admin-users function / provisioning set app_metadata.role) still start active.
select is((select active from profiles where id = test_helpers.fx('c1')), true, 'a coach created by the admin is active');
select test_helpers.login_as(test_helpers.fx('c1'), 'aal1');
select ok((select count(*) from athletes) > 0, 'that coach sees athletes');
reset role;

select * from finish();
rollback;
