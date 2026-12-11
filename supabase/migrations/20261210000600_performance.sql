-- Performance history (coach-defined tests, results, assessments, race results), sessions and attendance.

create type public.test_unit as enum ('time', 'distance', 'reps', 'points');
create type public.better_dir as enum ('lower', 'higher');
create type public.attendance_status as enum ('present', 'absent', 'excused');

create table public.tests (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  segment public.segment not null,
  unit public.test_unit not null,
  better public.better_dir not null,
  description text,
  target_group_ids uuid[],
  created_by uuid default auth.uid(),
  archived boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.test_results (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null references public.tests(id),
  athlete_id uuid not null references public.athletes(id) on delete cascade,
  date date not null,
  value numeric not null,
  notes text,
  recorded_by uuid default auth.uid()
);
create index test_results_athlete_idx on public.test_results(athlete_id, test_id, date);

create table public.assessments (
  id uuid primary key default gen_random_uuid(),
  athlete_id uuid not null references public.athletes(id) on delete cascade,
  date date not null,
  segment public.segment not null check (segment in ('natacao', 'ciclismo', 'corrida', 'transicoes')),
  score int not null check (score between 1 and 5),
  comment text,
  coach_id uuid default auth.uid()
);

create table public.race_results (
  id uuid primary key default gen_random_uuid(),
  athlete_id uuid not null references public.athletes(id) on delete cascade,
  date date not null,
  event_name text not null,
  distance text,
  category text,
  overall_seconds numeric,
  swim_seconds numeric, t1_seconds numeric, bike_seconds numeric, t2_seconds numeric, run_seconds numeric,
  position_overall int,
  position_category int,
  notes text
);

create table public.sessions (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id),
  starts_at timestamptz not null,
  segment public.segment,
  duration_minutes int check (duration_minutes > 0),
  location text,
  notes text,
  created_by uuid default auth.uid()
);

create table public.attendance (
  session_id uuid not null references public.sessions(id) on delete cascade,
  athlete_id uuid not null references public.athletes(id) on delete cascade,
  status public.attendance_status not null,
  primary key (session_id, athlete_id)
);

-- "1:05.3", "1:05,3", "65.3", "1:02:03" → seconds; numbers with either decimal separator for other units.
create or replace function public.parse_test_value(p text, p_unit public.test_unit) returns numeric
language plpgsql immutable as $$
declare s text := replace(trim(coalesce(p, '')), ',', '.'); parts text[]; n int;
begin
  if p_unit <> 'time' then
    if s !~ '^-?\d+(\.\d+)?$' then raise exception 'Valor inválido: %', p; end if;
    return s::numeric;
  end if;
  if s !~ '^\d+(:\d{1,2}){0,2}(\.\d+)?$' then raise exception 'Valor inválido: %', p; end if;
  parts := string_to_array(s, ':'); n := array_length(parts, 1);
  if n >= 2 and parts[n]::numeric >= 60 then raise exception 'Valor inválido: %', p; end if;
  if n = 3 and parts[2]::int >= 60 then raise exception 'Valor inválido: %', p; end if;
  return case n
    when 1 then parts[1]::numeric
    when 2 then parts[1]::numeric * 60 + parts[2]::numeric
    else parts[1]::numeric * 3600 + parts[2]::numeric * 60 + parts[3]::numeric end;
end $$;

create view public.v_test_bests with (security_invoker = true) as
select r.athlete_id, r.test_id,
       case when t.better = 'lower' then min(r.value) else max(r.value) end as best_value,
       (array_agg(r.date order by case when t.better = 'lower' then r.value else -r.value end, r.date))[1] as best_date,
       (array_agg(r.value order by r.date desc))[1] as latest_value,
       max(r.date) as latest_date,
       count(*) as result_count
from public.test_results r join public.tests t on t.id = r.test_id
group by r.athlete_id, r.test_id, t.better;

create or replace function public.tests_guard_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from test_results where test_id = old.id) then
    raise exception 'Teste com resultados: arquivar em vez de apagar';
  end if;
  return old;
end $$;
create trigger tests_guard_delete before delete on public.tests for each row execute function public.tests_guard_delete();

create or replace function public.session_group(p_session uuid) returns uuid
language sql stable security definer set search_path = public as $$ select group_id from sessions where id = p_session $$;

alter table public.tests        enable row level security;
alter table public.test_results enable row level security;
alter table public.assessments  enable row level security;
alter table public.race_results enable row level security;
alter table public.sessions     enable row level security;
alter table public.attendance   enable row level security;

create policy tests_select on public.tests for select to authenticated using (is_staff());
create policy tests_insert on public.tests for insert to authenticated with check (is_staff());
create policy tests_update on public.tests for update to authenticated
  using (is_admin() or (is_staff() and created_by = auth.uid())) with check (is_admin() or (is_staff() and created_by = auth.uid()));
create policy tests_delete on public.tests for delete to authenticated using (is_admin() or (is_staff() and created_by = auth.uid()));

create policy tr_select on public.test_results for select to authenticated using (is_staff());
create policy tr_write  on public.test_results for all to authenticated
  using (is_own_group(athlete_group(athlete_id))) with check (is_own_group(athlete_group(athlete_id)));
create policy as_select on public.assessments for select to authenticated using (is_staff());
create policy as_write  on public.assessments for all to authenticated
  using (is_own_group(athlete_group(athlete_id))) with check (is_own_group(athlete_group(athlete_id)));
create policy rr_select on public.race_results for select to authenticated using (is_staff());
create policy rr_write  on public.race_results for all to authenticated
  using (is_own_group(athlete_group(athlete_id))) with check (is_own_group(athlete_group(athlete_id)));
create policy se_select on public.sessions for select to authenticated using (is_staff());
create policy se_write  on public.sessions for all to authenticated
  using (is_own_group(group_id)) with check (is_own_group(group_id));
create policy at_select on public.attendance for select to authenticated using (is_staff());
create policy at_write  on public.attendance for all to authenticated
  using (is_own_group(session_group(session_id))) with check (is_own_group(session_group(session_id)));

revoke all on public.tests, public.test_results, public.assessments, public.race_results,
  public.sessions, public.attendance, public.v_test_bests from anon;

create trigger audit after insert or update or delete on public.tests        for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.test_results for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.assessments  for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.race_results for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.sessions     for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.attendance   for each row execute function public.audit_row();
