-- Core schema: groups, profiles, coaches, athletes, club settings and group-scoped RLS.
-- Group mode ('open' | 'by_group') is a per-installation setting; see spec §6.0.

create type public.app_role as enum ('admin', 'coach');
create type public.athlete_status as enum ('active', 'inactive', 'injured');
create type public.segment as enum ('natacao', 'ciclismo', 'corrida', 'transicoes', 'outro');

create table public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  description text,
  active boolean not null default true,
  sort_order int
);

create table public.club_settings (
  id boolean primary key default true check (id),
  club_name text not null,
  logo_path text,
  primary_color text,
  edition text not null default 'free' check (edition in ('free', 'pro')),
  group_mode text not null default 'by_group' check (group_mode in ('open', 'by_group')),
  default_group_id uuid references public.groups(id)
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text,
  role public.app_role not null default 'coach',
  active boolean not null default true,
  must_change_password boolean not null default true,
  biometric_mode text check (biometric_mode in ('strong', 'weak')),
  app_version text
);

create table public.coach_groups (
  coach_id uuid not null references public.profiles(id) on delete cascade,
  group_id uuid not null references public.groups(id) on delete cascade,
  primary key (coach_id, group_id)
);

create table public.athletes (
  id uuid primary key default gen_random_uuid(),
  first_name text not null,
  last_name text not null,
  date_of_birth date,
  sex text check (sex in ('M', 'F', 'O')),
  photo_path text,
  phone text,
  group_id uuid not null references public.groups(id),
  status public.athlete_status not null default 'active',
  join_date date,
  membership_number text,
  ftp_licence text unique,
  licence_expiry date,
  medical_exam_expiry date,
  emergency_name text,
  emergency_phone text,
  guardian_name text,
  guardian_phone text,
  guardian_relationship text,
  consent_date date,
  image_consent boolean,
  consent_by text check (consent_by in ('self', 'guardian')),
  level_swim text,
  level_bike text,
  level_run text,
  equipment_notes text,
  notes text,
  created_at timestamptz not null default now(),
  created_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  updated_by uuid default auth.uid()
);
create index athletes_group_idx on public.athletes(group_id);

create table public.athlete_private (
  athlete_id uuid primary key references public.athletes(id) on delete cascade,
  nif text,
  address text,
  postal_code text,
  locality text,
  email text,
  guardian_email text
);

create table public.athlete_medical (
  athlete_id uuid primary key references public.athletes(id) on delete cascade,
  medical_notes text
);

-- ---------- helpers ----------
create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles p where p.id = auth.uid() and p.active)
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles p where p.id = auth.uid() and p.active and p.role = 'admin')
     and coalesce(auth.jwt() ->> 'aal', '') = 'aal2'
$$;

create or replace function public.group_mode() returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select group_mode from club_settings), 'by_group')
$$;

create or replace function public.is_own_group(gid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select case
    when not public.is_staff() then false
    when public.group_mode() = 'open' then true
    else public.is_admin()
      or exists (select 1 from coach_groups cg where cg.coach_id = auth.uid() and cg.group_id = gid)
  end
$$;

create or replace function public.athlete_group(p_athlete uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select group_id from athletes where id = p_athlete
$$;

-- ---------- triggers ----------
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, email, role, full_name)
  values (new.id, new.email,
          coalesce((new.raw_app_meta_data ->> 'role')::app_role, 'coach'),
          new.raw_user_meta_data ->> 'full_name');
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.athletes_before_write() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' and new.group_id is null and group_mode() = 'open' then
    new.group_id := (select default_group_id from club_settings);
  end if;
  if tg_op = 'UPDATE' then
    if new.group_id is distinct from old.group_id and group_mode() = 'by_group' and not is_admin() then
      raise exception 'Só o administrador pode mudar o grupo';
    end if;
    new.updated_at := now();
    new.updated_by := auth.uid();
  end if;
  return new;
end $$;
create trigger athletes_before_write before insert or update on public.athletes
  for each row execute function public.athletes_before_write();

create or replace function public.club_settings_guard() returns trigger
language plpgsql as $$
begin
  if new.edition is distinct from old.edition and coalesce(auth.role(), '') <> 'service_role'
     and current_user <> 'postgres' then
    raise exception 'Edição só alterável pelo fornecedor';
  end if;
  return new;
end $$;
create trigger club_settings_guard before update on public.club_settings
  for each row execute function public.club_settings_guard();

-- ---------- RLS ----------
alter table public.groups          enable row level security;
alter table public.club_settings   enable row level security;
alter table public.profiles        enable row level security;
alter table public.coach_groups    enable row level security;
alter table public.athletes        enable row level security;
alter table public.athlete_private enable row level security;
alter table public.athlete_medical enable row level security;

create policy groups_select on public.groups for select to authenticated using (is_staff());
create policy groups_write  on public.groups for all    to authenticated using (is_admin()) with check (is_admin());

create policy settings_select on public.club_settings for select to authenticated using (is_staff());
create policy settings_update on public.club_settings for update to authenticated using (is_admin()) with check (is_admin());

create policy profiles_select on public.profiles for select to authenticated using (is_staff());
create policy profiles_update on public.profiles for update to authenticated using (is_admin()) with check (is_admin());

create policy coach_groups_select on public.coach_groups for select to authenticated using (is_staff());
create policy coach_groups_write  on public.coach_groups for all    to authenticated using (is_admin()) with check (is_admin());

create policy athletes_select on public.athletes for select to authenticated using (is_staff());
create policy athletes_insert on public.athletes for insert to authenticated with check (is_own_group(group_id));
create policy athletes_update on public.athletes for update to authenticated
  using (is_own_group(group_id)) with check (is_own_group(group_id));
create policy athletes_delete on public.athletes for delete to authenticated using (is_admin());

create policy private_all on public.athlete_private for all to authenticated
  using (is_own_group(athlete_group(athlete_id))) with check (is_own_group(athlete_group(athlete_id)));
create policy medical_all on public.athlete_medical for all to authenticated
  using (is_own_group(athlete_group(athlete_id))) with check (is_own_group(athlete_group(athlete_id)));

-- anon gets nothing: no policies for anon, and no table privileges either.
revoke all on all tables in schema public from anon;
