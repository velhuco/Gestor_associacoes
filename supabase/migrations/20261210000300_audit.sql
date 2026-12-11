-- Audit log: row changes via trigger, business events via log_event(). Admin-only read; no direct writes.

create table public.audit_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  actor uuid default auth.uid(),
  action text not null,
  table_name text,
  row_id uuid,
  details jsonb
);
create index audit_log_at_idx on public.audit_log(at desc);

alter table public.audit_log enable row level security;
create policy audit_select on public.audit_log for select to authenticated using (is_admin());
revoke insert, update, delete on public.audit_log from authenticated, anon;

create or replace function public.log_event(p_action text, p_details jsonb default '{}'::jsonb) returns void
language sql security definer set search_path = public as $$
  insert into audit_log (action, details) values (p_action, p_details)
$$;
revoke execute on function public.log_event(text, jsonb) from anon;

create or replace function public.audit_row() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  r jsonb := to_jsonb(coalesce(new, old));
  o jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  n jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
begin
  if tg_table_name = 'athlete_medical' then
    -- never copy health data into the log
    o := case when o is not null then jsonb_build_object('athlete_id', o->'athlete_id') end;
    n := case when n is not null then jsonb_build_object('athlete_id', n->'athlete_id') end;
  end if;
  insert into audit_log (action, table_name, row_id, details)
  values (lower(tg_op), tg_table_name, coalesce(r->>'id', r->>'athlete_id')::uuid,
          jsonb_build_object('old', o, 'new', n));
  return coalesce(new, old);
end $$;

create trigger audit after insert or update or delete on public.athletes        for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.athlete_private for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.athlete_medical for each row execute function public.audit_row();
create trigger audit after insert or update or delete on public.coach_groups    for each row execute function public.audit_row();
