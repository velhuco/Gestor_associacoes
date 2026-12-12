-- Only active staff (or Edge Functions on the service role, which have no auth.uid()) may write to the change log.
create or replace function public.log_event(p_action text, p_details jsonb default '{}'::jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not is_staff() then
    raise exception 'Sem acesso' using errcode = '42501';
  end if;
  -- service-role calls have no auth.uid(); the Edge Function passes the acting admin in details.actor
  insert into audit_log (actor, action, details)
  values (coalesce(auth.uid(), nullif(p_details ->> 'actor', '')::uuid), p_action, p_details);
end $$;
revoke execute on function public.log_event(text, jsonb) from public, anon;
grant execute on function public.log_event(text, jsonb) to authenticated, service_role;
