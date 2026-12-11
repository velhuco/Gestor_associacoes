-- LOCAL ONLY: development data and pgTAP helpers. Production clubs are set up by scripts/provision-club.ts.

insert into public.groups (name, sort_order) values
  ('Iniciação 1', 1), ('Iniciação 2', 2), ('Formação', 3), ('Formação Avançada', 4);
insert into public.club_settings (club_name, group_mode, default_group_id)
  select 'Triatlo Viseu', 'open', id from public.groups where name = 'Iniciação 1';

-- ---------- test helpers ----------
create schema if not exists test_helpers;
grant usage on schema test_helpers to authenticated, anon;

create table test_helpers.fixture (key text primary key, id uuid not null);
grant select on test_helpers.fixture to authenticated, anon;

create or replace function test_helpers.fx(p_key text) returns uuid
language sql stable as $$ select id from test_helpers.fixture where key = p_key $$;
grant execute on function test_helpers.fx(text) to authenticated, anon;

create or replace function test_helpers.create_user(p_email text, p_role public.app_role) returns uuid
language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', p_email,
          jsonb_build_object('role', p_role), '{}'::jsonb, now(), now());
  return v;
end $$;

create or replace function test_helpers.login_as(p_uid uuid, p_aal text default 'aal2') returns void
language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', p_uid, 'role', 'authenticated', 'aal', p_aal)::text, true);
end $$;

create or replace function test_helpers.logout() returns void
language plpgsql as $$
begin
  perform set_config('role', 'anon', true);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
end $$;

create or replace function test_helpers.set_mode(p text) returns void
language sql as $$ update public.club_settings set group_mode = p $$;

create or replace function test_helpers.make_fixture() returns void
language plpgsql as $$
declare g1 uuid; g2 uuid; adm uuid; c1 uuid; c2 uuid; a1 uuid; a2 uuid;
begin
  insert into public.groups (name, sort_order) values ('G1', 10) returning id into g1;
  insert into public.groups (name, sort_order) values ('G2', 11) returning id into g2;
  adm := test_helpers.create_user('admin@test.local', 'admin');
  c1  := test_helpers.create_user('c1@test.local', 'coach');
  c2  := test_helpers.create_user('c2@test.local', 'coach');
  insert into public.coach_groups (coach_id, group_id) values (c1, g1), (c2, g2);
  insert into public.athletes (first_name, last_name, date_of_birth, group_id) values ('Ana', 'Um', '2015-03-05', g1) returning id into a1;
  insert into public.athletes (first_name, last_name, date_of_birth, group_id) values ('Bruno', 'Dois', '2012-07-01', g2) returning id into a2;
  insert into public.athlete_private (athlete_id, nif) values (a1, '111'), (a2, '222');
  insert into public.athlete_medical (athlete_id, medical_notes) values (a1, 'asma'), (a2, 'diabetes');
  insert into test_helpers.fixture values ('g1', g1), ('g2', g2), ('admin', adm), ('c1', c1), ('c2', c2), ('a1', a1), ('a2', a2);
end $$;

-- season + Iniciação 1 age rule (club letter: born 2018–2020 → ages 6–8 in 2026)
insert into public.seasons (name, reference_year, change_date) values ('2026/27', 2026, '2026-09-01');
insert into public.group_age_rules (group_id, ages)
  select id, int4range(6, 9) from public.groups where name = 'Iniciação 1';
