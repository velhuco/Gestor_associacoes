-- Weekly training timetable per group; sessions are generated from it so attendance opens on a ready session.
-- Reverses the 2026-12-10 "no timetable" decision (club request, 2026-12-11).

create table public.training_slots (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  weekday smallint not null check (weekday between 1 and 7),          -- ISO: Monday = 1 … Sunday = 7
  start_time time not null,
  duration_minutes int not null check (duration_minutes > 0),
  segment public.segment,
  location text,
  active boolean not null default true,
  valid_from date,
  valid_to date,
  check (valid_to is null or valid_from is null or valid_to >= valid_from)
);
create index training_slots_group_idx on public.training_slots(group_id, weekday);

alter table public.sessions
  add column slot_id uuid references public.training_slots(id) on delete set null,
  add column slot_date date,
  add column cancelled boolean not null default false;
create unique index sessions_slot_date_uq on public.sessions(slot_id, slot_date) where slot_id is not null;

alter table public.training_slots enable row level security;
create policy ts_select on public.training_slots for select to authenticated using (is_staff());
create policy ts_write  on public.training_slots for all to authenticated
  using (is_own_group(group_id)) with check (is_own_group(group_id));
revoke all on public.training_slots from anon;
create trigger audit after insert or update or delete on public.training_slots for each row execute function public.audit_row();

-- Create the sessions of every active slot between two dates (inclusive). Idempotent: an existing session
-- (cancelled or not) for the same slot and day is left alone. Returns the number of sessions created.
create or replace function public.generate_sessions(p_from date, p_to date) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is not null and not is_staff() then
    raise exception 'Não autorizado' using errcode = '42501';
  end if;
  if p_to < p_from or p_to - p_from > 92 then
    raise exception 'Intervalo inválido';
  end if;
  insert into sessions (group_id, starts_at, segment, duration_minutes, location, slot_id, slot_date, created_by)
  select s.group_id, (d::date + s.start_time) at time zone 'Europe/Lisbon', s.segment, s.duration_minutes, s.location,
         s.id, d::date, null
    from training_slots s
    join groups g on g.id = s.group_id and g.active
    cross join generate_series(p_from, p_to, interval '1 day') d
   where s.active
     and extract(isodow from d) = s.weekday
     and (s.valid_from is null or d::date >= s.valid_from)
     and (s.valid_to is null or d::date <= s.valid_to)
  on conflict (slot_id, slot_date) where slot_id is not null do nothing;
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.generate_sessions(date, date) from public, anon;
grant execute on function public.generate_sessions(date, date) to authenticated, service_role;

-- Every night, keep two weeks of sessions ahead.
select cron.schedule('generate-sessions', '15 3 * * *',
  $$select public.generate_sessions(current_date, current_date + 14)$$);
