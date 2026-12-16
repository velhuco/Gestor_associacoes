-- Support for the admin-users Edge Function: actor on service-role events, session revocation.

create or replace function public.log_event(p_action text, p_details jsonb default '{}'::jsonb) returns void
language sql security definer set search_path = public as $$
  -- service-role calls have no auth.uid(); the Edge Function passes the acting admin in details.actor
  insert into audit_log (actor, action, details)
  values (coalesce(auth.uid(), nullif(p_details ->> 'actor', '')::uuid), p_action, p_details)
$$;
revoke execute on function public.log_event(text, jsonb) from anon;

create or replace function public.revoke_user_sessions(p_user uuid) returns void
language sql security definer set search_path = public, auth as $$
  delete from auth.sessions where user_id = p_user;
$$;
revoke execute on function public.revoke_user_sessions(uuid) from public, anon, authenticated;
grant execute on function public.revoke_user_sessions(uuid) to service_role;

-- GoTrue inserts the user and writes app_metadata afterwards: keep profiles.role in sync on update.
-- raw_app_meta_data is writable only through the service role (admin API), never by the user.
create or replace function public.sync_profile_role() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.raw_app_meta_data ->> 'role' in ('admin', 'coach') then
    update profiles set role = (new.raw_app_meta_data ->> 'role')::app_role
     where id = new.id and role is distinct from (new.raw_app_meta_data ->> 'role')::app_role;
  end if;
  return new;
end $$;
create trigger on_auth_user_role_changed after update of raw_app_meta_data on auth.users
  for each row execute function public.sync_profile_role();
