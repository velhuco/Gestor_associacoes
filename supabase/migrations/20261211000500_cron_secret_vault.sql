-- The weekly dump's shared secret has one home: Vault ('cron_secret'). run_weekly_dump() sends it;
-- the export-xlsx Edge Function checks it with this RPC (service role only), so no copy is kept
-- as an Edge Function secret and nobody needs to see or type it.

create or replace function public.check_cron_secret(p_secret text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select decrypted_secret = p_secret from vault.decrypted_secrets where name = 'cron_secret' limit 1),
    false)
$$;
revoke execute on function public.check_cron_secret(text) from public, anon, authenticated;
grant execute on function public.check_cron_secret(text) to service_role;
