-- Expiry alerts, device reporting from the app, password-change flag, app config (version banner).

create view public.v_expiry_alerts with (security_invoker = true) as
select a.id as athlete_id, a.group_id, a.first_name || ' ' || a.last_name as athlete_name,
       x.kind, x.expiry_date,
       case when x.expiry_date < current_date then 'expired' else 'expiring' end as state
from public.athletes a
cross join lateral (values ('licence', a.licence_expiry), ('medical', a.medical_exam_expiry)) as x(kind, expiry_date)
where a.status in ('active', 'injured')
  and x.expiry_date is not null
  and x.expiry_date <= current_date + 30;

create or replace function public.report_device(p_biometric_mode text, p_app_version text) returns void
language sql security definer set search_path = public as $$
  update profiles set biometric_mode = p_biometric_mode, app_version = p_app_version where id = auth.uid()
$$;

create or replace function public.password_changed() returns void
language sql security definer set search_path = public as $$
  update profiles set must_change_password = false where id = auth.uid()
$$;

revoke execute on function public.report_device(text, text), public.password_changed() from anon, public;
grant execute on function public.report_device(text, text), public.password_changed() to authenticated;

create table public.app_config (key text primary key, value text not null);
insert into public.app_config values ('latest_app_version', '0.0.0'), ('apk_url', '');
alter table public.app_config enable row level security;
create policy cfg_select on public.app_config for select to authenticated using (is_staff());
create policy cfg_write  on public.app_config for all    to authenticated using (is_admin()) with check (is_admin());
revoke all on public.app_config, public.v_expiry_alerts from anon;
