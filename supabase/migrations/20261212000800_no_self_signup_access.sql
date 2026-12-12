-- Public sign-up must never give access to athletes' data (security review 2026-12-12).
-- app_metadata can only be written with the service role (admin-users function, provisioning, dashboard SQL);
-- user_metadata is chosen by whoever signs up. So:
--   * an account starts active only when app_metadata carries a role (made by the club);
--   * a self-registered account starts inactive (is_staff() false: it sees nothing) and is always a coach;
--   * when the club later gives an account a role through app_metadata, it is activated.

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, email, role, full_name, active)
  values (new.id, new.email,
          coalesce((new.raw_app_meta_data ->> 'role')::app_role, 'coach'),
          new.raw_user_meta_data ->> 'full_name',
          coalesce((new.raw_app_meta_data ->> 'role') in ('admin', 'coach'), false));
  return new;
end $$;

create or replace function public.sync_profile_role() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.raw_app_meta_data ->> 'role' in ('admin', 'coach') then
    update profiles set role = (new.raw_app_meta_data ->> 'role')::app_role,
                        active = active or (old.raw_app_meta_data ->> 'role') is null
     where id = new.id;
  end if;
  return new;
end $$;

-- Nobody but the database runs these trigger functions.
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.sync_profile_role() from public, anon, authenticated;
