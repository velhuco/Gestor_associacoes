# Backend runbook

One installation per club: its own Supabase project (EU), its own config file in `clubs/`, the same code.
Commands run from the repository root. Never commit keys: pass them on the command line or via env.

## New club in 6 steps

1. **Config:** `cp clubs/example.json clubs/<slug>.json`, then edit it:
   - name, `group_mode` (`open`: every coach edits everything; `by_group`: coaches edit their own groups);
   - groups and age ranges (they must not overlap), default group, season, first admin email.
   - optional `tests`: the club's standard tests (`name`, `segment`, `unit` = time | distance | reps | points | cm | percent, `better` = lower | higher). Only missing ones are created, and existing tests and their results are never changed.
   - optional `alavanca_formula`: `esquelico` (default), `perna_altura` or `manual`.
2. **Project:** create a Supabase project named `<slug>` (region `eu-central-1`, free plan). Note the project ref, DB password, URL and service-role key.
   - **Turn off public sign-up straight away:** Authentication → Sign In / Providers → "Allow new users to sign up" off. Accounts are only made by the admin (panel → Treinadores) or in the dashboard. The database also keeps any account without a role in `app_metadata` inactive, so it sees no athlete data, but sign-up left on still lets strangers create accounts and trigger emails.
3. **Link and push the schema:**
   ```bash
   npx supabase link --project-ref <ref>
   npx supabase db push
   ```
4. **Functions and Vault secrets:**
   ```bash
   npx supabase functions deploy admin-users
   npx supabase functions deploy export-xlsx --no-verify-jwt   # also pinned in config.jsonc
   psql "$DB_URL" -c "select vault.create_secret('https://<ref>.supabase.co', 'project_url');" \
                  -c "select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'cron_secret');"
   ```
   The cron secret is generated inside the database and lives only in Vault: `run_weekly_dump()` sends it and
   `export-xlsx` checks it with `check_cron_secret()`. Nobody needs to see or copy it. (`CRON_SECRET` as an
   Edge Function env var is only a local-dev fallback.)
5. **Provision the club:**
   ```bash
   deno run -A scripts/provision-club.ts clubs/<slug>.json \
     --url https://<ref>.supabase.co --service-key "$SERVICE_ROLE_KEY" --temp-password '<≥10 chars>'
   ```
   It is idempotent, so re-run it after editing the config. Give the temporary password to the admin in person; no email is sent. On first login the admin changes it and enrols TOTP (2FA).
6. **Backups:** in the club's GitHub repo or environment, set the secrets `SUPABASE_DB_URL`, `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY`, plus the variable `BACKUP_ENABLED=true`. Run `db-backup` once by hand and check that `backups/` has a dump.

**Check:**
- Weekly dump end to end: `select public.run_weekly_dump();`, then a moment later
  `select status_code, content from net._http_response order by id desc limit 1;` shows `200` and `{"path":"weekly/<date>.xlsx"}`.
- An anonymous call is refused: `POST /rest/v1/rpc/log_event` with only the publishable key returns 401.
- Security advisors: no "RLS disabled" and no "anon can execute SECURITY DEFINER" findings.
  Expected and accepted: "pg_net in public" (cannot be moved) and "signed-in users can execute SECURITY DEFINER"
  (each RPC checks `is_admin()`/`is_staff()` inside).

## Training timetable

Each club's weekly timetable is data, not a migration. For Triatlo Viseu run `supabase/club/triatlo-viseu-timetable.sql`
once (SQL editor or `psql`): it replaces the four groups' slots and generates the next 14 days. After that the
`generate-sessions` cron job (03:15 UTC daily) keeps two weeks ahead. Check: `select count(*) from training_slots;` (16)
and `select jobname from cron.job;` (`weekly-dump`, `generate-sessions`). Staging: loaded 2026-12-11 (16 slots, 32 sessions).

## Restore from backup

1. Download `backups/db-YYYY-MM-DD.dump` (Studio → Storage, as admin).
2. Run:
   ```bash
   pg_restore --clean --if-exists --no-owner -d "$DB_URL" db-YYYY-MM-DD.dump
   ```
3. If only data is needed, use the weekly Excel in `exports/weekly/` and re-import it (`import_preview` → `import_commit`).

## Rotate or replace the admin

- Another admin (with 2FA) calls `admin-users` with `reset_password`. This ends the user's sessions and forces a password change.
- If the only admin is lost: re-run `provision-club.ts` with a new `first_admin.email`. That creates a second admin. Then disable the old account with `admin-users` `disable`.
- If a TOTP device is lost: in Studio → Authentication → the user → delete the MFA factor, then reset the password.

## Handover to the club (go-live)

Transfer the Supabase project to the club's organisation (Project settings → Transfer), along with the Vercel project and the Android keystore. Then rotate the service-role key and the cron secret (`select vault.update_secret((select id from vault.secrets where name = 'cron_secret'), encode(extensions.gen_random_bytes(32), 'hex'));`).

## Installations

| Club | Project | Region | Status |
|---|---|---|---|
| Triatlo Viseu (**production** since 2026-12-16, formerly staging; see go-live.md) | `kmbeiblxrlvuedkepndz` | eu-central-1 | Schema + functions + Vault + club config done 2026-12-11; migrations to `20261212000700` and export-xlsx v3 deployed 2026-12-11; test APKs at `releases/gestor-atletas-0.1.0-teste.apk` and `releases/gestor-atletas-0.1.1-teste.apk` (2026-12-15, readable tabs; debug-signed, same key, installs over 0.1.0); panel on Vercel at https://gestorassociacoes.vercel.app (production branch `feat/members-and-profile`, root `web`); first admin created and 38 members loaded from the club list 2026-12-11 |

## Local development

```bash
npx supabase start -x studio,imgproxy,logflare,vector,supavisor,mailpit
npx supabase test db                                       # pgTAP
echo CRON_SECRET=local-cron-secret > supabase/functions/.env.local
npx supabase functions serve --env-file supabase/functions/.env.local &
eval "$(npx supabase status -o env)"; export API_URL ANON_KEY SERVICE_ROLE_KEY
deno test -A supabase/functions scripts                    # Deno unit + integration
```
Behind a TLS-intercepting proxy, the Edge runtime container must trust the proxy CA: append it to `/etc/ssl/certs/ca-certificates.crt` inside `supabase_edge_runtime_*`.
