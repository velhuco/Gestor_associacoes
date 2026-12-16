# Go-live: Triatlo Viseu (target Friday 18 Dec 2026)

Scope (Ricardo, 2026-12-16): **web panel + Android app**. All coaches use Android; iPhone (TestFlight) comes later.
The Supabase free plan allows two active projects, so the former staging project **`kmbeiblxrlvuedkepndz` is now
production**. Its data is real (38 members, Helder's edits, attendance, measurements): never reset or re-seed it.

## Done (2026-12-16)

- [x] Club decisions TD-1, 2, 3, 8, 9, 10 closed (`docs/tech-debt.md`); `club_settings`: alavanca `manual`, colour `#98c43b`.
- [x] Postcodes normalised to `xxxx-xxx` (3 reformatted, 6 missing/invalid set to `3500-000`, as decided).
- [x] TD-11: `jwt_expiry` 900 s in `supabase/config.jsonc`. TD-12: export alert banner on the dashboard.
- [x] Uptime check `.github/workflows/uptime.yml` (free; also keeps the free project from pausing).
- [x] Guides: `docs/club/guia-do-treinador.md`, `docs/club/guia-do-administrador.md`.
- [x] All migrations up to `log_every_medical_read` applied; security advisors show only the accepted warnings.

## Ricardo (Supabase dashboard, ~10 min)

- [ ] Authentication → Sign In / Providers: **"Allow new users to sign up" is off**.
- [ ] Authentication → Sessions (or JWT settings): access token expiry **900** seconds.
- [ ] Authentication → URL Configuration: Site URL = the production panel address.
- [ ] Project settings → General: rename the project from `triatlo-viseu-staging` to `triatlo-viseu` (optional, cosmetic).

## Vercel (after PR #10 merges into `main`)

- [ ] Project → Settings → Git → Production Branch: `main` (today it is `feat/members-and-profile`). Redeploy.
- [ ] Check https://gestorassociacoes.vercel.app/entrar answers, sign in as admin with TOTP.

## GitHub

`SUPABASE_SERVICE_ROLE_KEY` may hold either the legacy `service_role` JWT or a new `sb_secret_…` key. The backup and
release scripts send the key as both `apikey` and `Authorization: Bearer` with the same value, which Supabase accepts
for the new keys (the gateway swaps in an internal JWT), so both work unchanged.

- [ ] Actions variables: `PROD_PANEL_URL`, `PROD_SUPABASE_URL`, `PROD_SUPABASE_PUBLISHABLE_KEY`; run **uptime** once by hand.
- [ ] Backups (backend runbook step 6): secrets `SUPABASE_DB_URL`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`,
      variable `BACKUP_ENABLED=true`; run **db-backup** once and check `backups/` has a dump.
- [ ] Your GitHub notifications: Actions → "Send notifications for failed workflows only" on (that is the alert).

## Android release (guided, with Ricardo)

- [ ] Create the club keystore on Ricardo's computer (`docs/runbook/app.md` → Releasing, step 1). Two safe copies.
- [ ] GitHub environment `release` with the keystore secrets, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`,
      variable `ANDROID_CERT_SHA256`.
- [ ] `version: 1.0.0+3` in `app/pubspec.yaml`, tag `app-v1.0.0`; the workflow publishes the APK and sets `app_config`.
- [ ] The test APKs (0.1.x) were debug-signed: coaches must **uninstall them once** and install 1.0.0
      (different signing key). Data lives on the server; nothing is lost.

## Thursday: smoke test (instead of a full UAT week)

Run the real-device checklist in `docs/runbook/app.md` rows 1–3, 5, 8, 9–10, 13–14 on Helder's phone and one other
Android, with the 1.0.0 release. Write date, phone and result next to each row. Anything red blocks Friday.

## Friday: launch

- [ ] Admin: Definições do clube → show the QR; each coach installs 1.0.0 and signs in (`docs/club/instalar-app.md`).
- [ ] Create the remaining coach accounts in Treinadores e grupos; hand temporary passwords over in person.
- [ ] Send coaches `guia-do-treinador` (PDF export of the markdown).

## After go-live (not blocking Friday)

- iPhone: club Apple Developer account (D-U-N-S for an organisation), Mac build, TestFlight.
- Consent dates: forms are signed since the start of 2026, but `consent_date` is empty for all 38 athletes. Fill it
  (bulk via import, or per athlete) so the record shows it.
- Block-cancel of sessions for holidays (TD-9 follow-up).
- A separate staging project again when the club moves to Pro or frees a slot; until then, test on a local stack.
- Error tracking (e.g. Sentry free tier) needs an account: decide with Ricardo.
- Transfer Supabase / Vercel / keystore to the club and rotate the service-role key and cron secret (backend runbook).
