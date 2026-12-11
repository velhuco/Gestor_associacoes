-- Seasons, age rules, FTP escalões (informational), exceptions and the semi-automatic season change.
-- The season change only works in 'by_group' mode (spec §6.0).

create table public.seasons (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  reference_year int not null,
  change_date date not null,
  applied_at timestamptz
);

create table public.group_age_rules (
  group_id uuid primary key references public.groups(id) on delete cascade,
  ages int4range not null,
  exclude using gist (ages with &&)
);

create table public.escaloes (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  ages int4range not null,
  sort_order int
);

create table public.group_exceptions (
  id uuid primary key default gen_random_uuid(),
  athlete_id uuid not null references public.athletes(id) on delete cascade,
  kind text not null check (kind in ('keep', 'place')),
  target_group_id uuid references public.groups(id),
  reason text not null check (length(trim(reason)) > 0),
  set_by uuid default auth.uid(),
  set_at timestamptz not null default now(),
  active boolean not null default true,
  check (kind = 'keep' or target_group_id is not null)
);
create unique index group_exceptions_one_active on public.group_exceptions(athlete_id) where active;

create or replace function public.age_in_season(dob date, ref_year int) returns int
language sql immutable as $$ select ref_year - extract(year from dob)::int $$;

create or replace function public.group_for_age(p_age int) returns uuid
language sql stable security definer set search_path = public as $$
  select group_id from group_age_rules where ages @> p_age
$$;

create or replace function public.escalao_for(dob date, ref_year int) returns text
language sql stable security definer set search_path = public as $$
  select name from escaloes where ages @> age_in_season(dob, ref_year) order by sort_order limit 1
$$;

create or replace function public.season_change_preview(p_season uuid)
returns table (athlete_id uuid, athlete_name text, current_group_id uuid, proposed_group_id uuid,
               age int, kind text, exception_id uuid, exception_reason text)
language plpgsql stable security definer set search_path = public as $$
declare v_year int;
begin
  if group_mode() = 'open' then raise exception 'Mudança de época desativada (modo aberto)'; end if;
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  select reference_year into v_year from seasons where id = p_season;
  return query
  with x as (
    select a.id, a.first_name || ' ' || a.last_name as nm, a.group_id as cur,
           age_in_season(a.date_of_birth, v_year) as ag,
           group_for_age(age_in_season(a.date_of_birth, v_year)) as rg,
           e.id as eid, e.reason as er
    from athletes a
    left join group_exceptions e on e.athlete_id = a.id and e.active
    where a.status in ('active', 'injured')
  )
  select x.id, x.nm, x.cur, x.rg, x.ag,
         case when x.rg is null then 'no_rule'
              when x.eid is not null then 'exception'
              else 'move' end,
         x.eid, x.er
  from x
  where x.rg is null or x.rg <> x.cur;
end $$;

create or replace function public.apply_season_change(p_season uuid, p_moves jsonb, p_new_exceptions jsonb)
returns int
language plpgsql security definer set search_path = public as $$
declare m jsonb; e jsonb; n int := 0;
begin
  if group_mode() = 'open' then raise exception 'Mudança de época desativada (modo aberto)'; end if;
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  for e in select * from jsonb_array_elements(coalesce(p_new_exceptions, '[]')) loop
    if length(trim(coalesce(e->>'reason', ''))) = 0 then raise exception 'Motivo obrigatório'; end if;
    update group_exceptions set active = false where athlete_id = (e->>'athlete_id')::uuid and active;
    insert into group_exceptions (athlete_id, kind, target_group_id, reason)
    values ((e->>'athlete_id')::uuid, e->>'kind', (e->>'target_group_id')::uuid, e->>'reason');
  end loop;
  for m in select * from jsonb_array_elements(coalesce(p_moves, '[]')) loop
    update athletes set group_id = (m->>'group_id')::uuid where id = (m->>'athlete_id')::uuid;
    n := n + 1;
  end loop;
  update seasons set applied_at = now() where id = p_season;
  perform log_event('season_change', jsonb_build_object('season', p_season, 'moved', n));
  return n;
end $$;

create or replace function public.move_athlete(p_athlete uuid, p_group uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  update athletes set group_id = p_group where id = p_athlete;
  perform log_event('move', jsonb_build_object('athlete_id', p_athlete, 'group_id', p_group, 'reason', p_reason));
end $$;

revoke execute on function public.season_change_preview(uuid), public.apply_season_change(uuid, jsonb, jsonb),
  public.move_athlete(uuid, uuid, text) from anon, public;
grant execute on function public.season_change_preview(uuid), public.apply_season_change(uuid, jsonb, jsonb),
  public.move_athlete(uuid, uuid, text) to authenticated;

alter table public.seasons          enable row level security;
alter table public.group_age_rules  enable row level security;
alter table public.escaloes         enable row level security;
alter table public.group_exceptions enable row level security;
create policy seasons_select on public.seasons          for select to authenticated using (is_staff());
create policy seasons_write  on public.seasons          for all    to authenticated using (is_admin()) with check (is_admin());
create policy rules_select   on public.group_age_rules  for select to authenticated using (is_staff());
create policy rules_write    on public.group_age_rules  for all    to authenticated using (is_admin()) with check (is_admin());
create policy esc_select     on public.escaloes         for select to authenticated using (is_staff());
create policy esc_write      on public.escaloes         for all    to authenticated using (is_admin()) with check (is_admin());
create policy exc_select     on public.group_exceptions for select to authenticated using (is_staff());
create policy exc_write      on public.group_exceptions for all    to authenticated using (is_admin()) with check (is_admin());
revoke all on public.seasons, public.group_age_rules, public.escaloes, public.group_exceptions from anon;

create trigger audit after insert or update or delete on public.group_exceptions for each row execute function public.audit_row();
