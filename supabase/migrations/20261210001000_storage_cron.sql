-- Private buckets for exports and DB backups, admin-only read; weekly automatic Excel dump via pg_cron + pg_net.

insert into storage.buckets (id, name, public) values ('exports', 'exports', false), ('backups', 'backups', false)
on conflict (id) do update set public = false;

-- Read/download: admins with 2FA only. No client writes: the service role (Edge Function, GitHub Action) uploads.
create policy exports_backups_admin_read on storage.objects for select to authenticated
  using (bucket_id in ('exports', 'backups') and public.is_admin());

-- Calls export-xlsx in cron mode. URL and secret live in Vault (set per installation by the provisioning script);
-- without them (local dev) the job is a no-op.
create or replace function public.run_weekly_dump() returns void
language plpgsql security definer set search_path = public as $$
declare
  v_url text := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url');
  v_secret text := (select decrypted_secret from vault.decrypted_secrets where name = 'cron_secret');
begin
  if v_url is null or v_secret is null then
    raise notice 'weekly-dump: project_url/cron_secret not set in Vault, skipping';
    return;
  end if;
  perform net.http_post(
    url := v_url || '/functions/v1/export-xlsx',
    headers := jsonb_build_object('content-type', 'application/json', 'x-cron-secret', v_secret),
    body := '{"scope":"all"}'::jsonb,
    timeout_milliseconds := 60000);
end $$;
revoke execute on function public.run_weekly_dump() from public, anon, authenticated;

select cron.schedule('weekly-dump', '0 22 * * 0', $$select public.run_weekly_dump()$$);
