# Changelog

One entry per sprint (8-minute time box). Newest first.

## 2026-12-23 · App 1.0.2 (Android)

- New Android release with the Performance tab (Gráficos de performance, PDF Simples / Performance) and the unlock for phones without biometrics (Authenticator code online, pattern offline).
- Brings the 1.0.0/1.0.1 release commits (arm64-only APK, go-live prep of 16 Dec) onto main, where they had never been merged.
## 2026-12-22 · App: phones without biometrics (Authenticator code online, pattern offline)

- Some coaches' phones have no fingerprint or face unlock, so the app refused to keep them signed in. Now the app checks the phone at sign-in: with biometrics it works as before; without, the coach draws an unlock pattern (5+ dots, twice) and adds the app to their authenticator app. Coaches who already use the panel's 2-step code skip that step: the same entry works.
- To unlock, the app checks whether the backend answers (Ricardo's choice, 2026-12-22). Online: the 6-digit authenticator code, checked by Supabase. Offline (e.g. at the pool): the pattern. If the connection drops while checking a code, the pattern takes over.
- Asked on every open and after 5 minutes away. 5 wrong codes or patterns in total, counted across app restarts, send the coach back to email and password. Only a salted PBKDF2 hash of the pattern is kept.
- The panel's Treinadores list shows "padrão" under Biometria. Migration `20261222000100` allows `'pattern'` in `profiles.biometric_mode`: applied to production on 2026-12-22 (needed before the new APK, or sign-in on those phones fails).
- Tests: unit `lock_controller_test` (pattern and code), `pattern_store_test`; widget `pattern_lock_test`; pgTAP `06_alerts_profile`.

## 2026-12-22 · Separador Performance

- App and web panel: **Gráficos de performance** and the **Exportar PDF** button move to a new **Performance** tab on the athlete record (asked by Ricardo: cleaner). The Testes tab keeps only results and assessments. The app bar's PDF icon stays.

## 2026-12-22 · Gráficos de performance and the performance PDF

- App, athlete record, "Testes" tab: new **Gráficos de performance**, one chart per test with two or more results (every result over time, latest labelled, best below).
- App, "Relatório do atleta": choose the PDF **Tipo**.
  - **Simples**: as before (period, "Só biometria", biometrics, attendance), but tests now show only the **latest result** of each test.
  - **Performance**: biometrics plus the **full history** of every test (all results, any date) and the **Gráficos de performance**; no attendance. File `performance-<nome>-<data>.pdf`.
- Web panel, same features: **Gráficos de performance** on the athlete's "Testes" tab, and an **Exportar PDF** button that opens the report (Tipo Simples / Performance, same content as the app) with "Guardar PDF / Imprimir" (the browser's save as PDF).
- Still nothing private in either PDF (no NIF, address, emails, phones, notes or medical notes).

## 2026-12-22 · Tests: Natação 200m and Corrida 800m

- Two new standard tests, asked by a coach: **Natação 200m** and **Corrida 800m** (time, lower is better). Added to `clubs/triatlo-viseu.json` and inserted in the Triatlo Viseu database on 2026-12-22, so they already show in "Novo resultado de teste".

## 2026-12-18 · Race results, test results and assessments in the panel

- Asked by a coach: **Cronometragem** has "+ Novo resultado" (event, date, distance, category, final and split times, overall and category position, notes), and **Testes** has "+ Novo resultado" (a test from the catalogue, date, value) and "+ Nova avaliação" (segment, 1 to 5, comment). Every row has **Corrigir** and **Eliminar** (with a confirmation).
- Times are read like the app and SQL `parse_test_value` ("1:05,3", "65.3", "1:02:03"; seconds or minutes from 60 refused). A test value is checked on the server against the unit of the chosen test. Dates cannot be in the future.
- Admins and coaches; RLS (`rr_write`, `tr_write`, `as_write`) decides which athletes, and the audit triggers log every change. New tests for the catalogue are still created in the app.
- Tests: unit `results.test.ts`; e2e in `atleta.spec.ts` (race; test result and assessment) and `treinador.spec.ts` (a coach records a race and an assessment).

## 2026-12-16 · Go-live preparation (web + Android, target 18 Dec)

- The former staging project is now production (free plan allows two projects). Its data is real and is kept.
- Club decisions recorded and applied: Iniciação 2 is 9–11, alavanca entered by hand, logo green `#98c43b`, postcodes `xxxx-xxx` (unknown ones `3500-000`), holidays cancelled session by session for now.
- Sessions: access tokens now last 15 minutes (was 1 hour), so a deactivated coach loses access sooner. The app and the panel renew them silently.
- Dashboard: "Atenção a exportações" when someone exports more than 3 times in 24 hours or between 23:00 and 07:00 Lisbon, with a link to that person's change log. Unit tests in `export-alerts.test.ts`.
- Free uptime check every 30 minutes (`uptime.yml`): panel, Supabase Auth, and that anonymous reads are still refused. It also keeps the free project from pausing.
- Guides in pt-PT: `docs/club/guia-do-treinador.md` and `docs/club/guia-do-administrador.md`. Launch checklist: `docs/runbook/go-live.md`.

## 2026-12-15 · Coaches in the web panel

- Coaches can now sign in to the panel, with the same 2-step code as admins (asked by the club).
- They see **Atletas** (list and record: data, attendance, measurements, timing, tests) and **Horário dos treinos**. What they can change is still decided by the database rules, the same as in the app.
- Admin pages (Painel, Treinadores e grupos, Importar, Exportar e cópias, Registo de alterações, Mudanças de grupo, Definições do clube, Novo atleta) send a coach back to Atletas. This is checked in the proxy (`lib/access.ts`, an allow-list), again in each admin page and action, and by RLS.
- Not shown to coaches: Anonimizar, Mudar de grupo, bulk actions and the Histórico tab (the change log is admin-only).
- Medical notes stay behind "Ver notas médicas", and **every** opening is now logged, whoever reads them (migration `20261215000100`). Before, a coach reading their own group, or any group in open mode, was not logged.
- Tests: unit `access.test.ts`; e2e `treinador.spec.ts`, and `auth.spec.ts` updated (a coach gets the 2-step step; a deactivated coach is refused); pgTAP `29_medical_read_always_logged` and `03_medical_gdpr` updated.

## 2026-12-15 · Correct or delete a measurement in the panel

- Each row of "Dados biométricos" now has **Corrigir** (the same form as "+ Nova medição", filled in) and **Eliminar** (asks to confirm). Asked by a coach after a wrong row dated 01/01/2021.
- Same checks as adding: ranges, no future date, one measurement per day. Both changes go to the audit history. Allowed to any coach in open mode (RLS `bm_write`), as before in the app.
- e2e: "a wrong measurement can be corrected or deleted in the panel".

## 2026-12-15 · App 0.1.1: readable athlete tabs

- Fixed: in the athlete record the tabs (Assiduidade, Biométricos, Cronometragem, Testes) were dark green on the dark green bar, so a coach could not find "Biométricos". They are now light on the bar (contrast checked by a test). Reported by a coach during testing.

## 2026-12-14 · Measurements in the web panel

- "Dados biométricos" in the panel now has "+ Nova medição": date, weight, height, sitting height at 90º and optional leg length (plus the lever when the club enters it by hand). Same checks as the phone app: limits, sitting height and leg below height, no future dates, one measurement per day. The lever is still calculated with the club's formula. Asked for by a coach during testing.

## 2026-12-14 · Fix: a member could not be put into a group

- A club member outside the school ("Sem grupo (só sócio)") had no way into a group: the edit form refused "escola" without a group, and "Mudar de grupo…" only showed for school athletes. Their card now has "Pôr num grupo…"; choosing a group (with a reason, kept in the history) puts them in the school and they stay a member. Reported by the club during testing.

## 2026-12-12 · Security re-test: children's data

- Fixed (critical): anyone could create an account with the public sign-up and get an active coach profile, which could read every athlete's details, private and medical data. New accounts are now inactive unless the admin gave them a role. Nobody had used it: staging held only the three admin accounts. Public sign-up must also be off in each club's Supabase settings (runbook, step 2).
- Removed table-wide rights the app never needed (empty a table, add triggers) from signed-in users, and every table right from anonymous visitors, including for tables added later.
- Fixed: the sign-in return link could be bent to another website with a hidden tab or line break ("/\t/site"). It now only ever returns to a panel page.
- Fixed: an account without access could still write entries into the change log. Only active staff and the server functions can now.
- Supply chain: the server functions now use exact library versions with a lockfile (before, each deploy took the newest version); CI tools (Supabase CLI, Deno, Semgrep, pnpm) are pinned and checked; CI jobs can only read the repository; npm versions less than 7 days old are never installed.
- Checked and fine: anonymous access to tables, functions and files is refused; the panel sends its security headers and needs sign-in on every page; no member's data is in the code history or the test app.

## 2026-12-11 · Sprints W4–W9 and A13: the rest of the web panel, privacy fixes, release builds and QR setup

- Athlete record in the panel (W4–W5): Dados pessoais with edit (refused if someone else changed the record first), Assiduidade, Dados biométricos, Cronometragem, Testes, Histórico. "Mudar de grupo…" with a reason, "Anonimizar…" unlocked only by typing the full name, "+ Novo atleta", and bulk move or deactivate from the list.
- Horário de treinos (W6), Treinadores e grupos with one-time passwords and age ranges per group (W7), the four-step Importar wizard for .xlsx and .csv files with a preview before anything is saved (W8).
- Exportar e cópias, Registo de alterações, Definições do clube with the app setup code and its QR, and Mudanças de grupo for the season change (W9).
- Fixed: signing in from a filtered page (for example "/atletas?alertas=1") now returns to the same filters.
- Fixed: after the two-step code was accepted, the panel could stay on the code screen instead of opening the page. Sign-in and the code screen now do a full page load.
- Privacy: reading another group's medical notes is logged in the database itself. Anonymising a person now also clears the coaches' assessment comments and hides that person's details in the change log.
- Phone app setup: "Ler código QR" opens the camera and reads the club's QR from Definições do clube. Typing or pasting the code still works. If the camera is refused, the app says how to allow it.
- Release builds (A13): a tag "app-v1.2.3" builds the Android app signed with the club's key, checks the signature, and publishes it with the "Nova versão disponível" link. The build refuses to run without the key. The steps, the iPhone (TestFlight) steps and a real-device checklist are in the runbook. A short Portuguese install guide for coaches is in docs/club/instalar-app.md.
- New packages: read-excel-file and papaparse in the panel; mobile_scanner in the app (licences checked).
- Tests: 182 app tests, 90 panel unit tests, 29 panel browser tests, 226 database tests, OSV scan clean. A signed release APK was built here with a throwaway key and its certificate checked.

## 2026-12-11 · Sprints A11–A12: alerts, export, new-version banner and athlete report in the phone app

- Alertas tab: licences and medical exams of the coach's groups, "Expirados" first, then "A expirar (30 dias)", with filter chips and days overdue or left. Tapping one opens the athlete's record. Dates follow Lisbon time.
- Exportar tab: generates the Excel file and opens the phone's share sheet. A coach in "by group" mode exports only their own groups; the admin, or any coach in "open" mode, can also export every athlete. It also shows the account (name, biometric mode, app version) and "Terminar sessão".
- Android shows "Nova versão disponível" with a download link when the admin publishes a newer version in the app settings (see the runbook). It stays hidden on iPhone, which updates through TestFlight.
- Athlete report: the "Relatório" button on an athlete's record builds a PDF with the biometric data, best tests and attendance for "Época" or the last 12 months, or biometrics only. It can be shared or saved, and carries a warning when the athlete is a minor.
- The report never includes NIF, address, emails, phones, notes or medical notes; tests check the PDF for them.
- New app packages: pdf, printing, share_plus, path_provider (licences checked in the security scan).
- Tests: 179 app tests, 10 tests against the local database (the Excel download needs the export function served locally), 210 database tests, OSV scan clean.

## 2026-12-11 · Sprint A10: batch test entry in the phone app

- The Testes tab opens "Registo de testes em lote": choose a test, a group and a date (today by default, never in the future), then type a value per athlete. Blank means the athlete did not do it.
- Each athlete shows their best so far ("melhor 0:40,8" or "sem resultados"). A value that beats it shows "Recorde pessoal" before saving.
- Times accept the same forms as the database (1:05,3 · 65.3 · 1:02:03). Anything else is flagged "Formato: m:ss,d" and "Guardar" stays off until it is fixed.
- "Guardar N resultados" writes them together. Without signal the values stay on the screen to try again; they are not queued like attendance.
- "Criar teste…" adds a test to the club catalogue (name, segment, unit, lower or higher is better, protocol).
- Fixed: tests imported in centimetres or percent made the athlete's Testes tab fail to load; the app now reads both units.
- Tests: 141 app tests, 7 tests against the local database, 210 database tests.

## 2026-12-11 · Sprints A6–A9: athletes, record, biometrics and tests in the phone app

- Atletas tab: the whole club list with search that ignores accents, filters by group, members and status, and alert chips for licences and medical exams. Long names wrap to two lines on a 360-wide phone.
- Athlete record with five tabs:
  - Ficha: details, guardians and a tap-to-call phone number. NIF, address and emails are shown only where the database allows it (hidden in "by group" mode for other groups).
  - Assiduidade: presence rate, totals and the full history.
  - Biométricos: height, weight and other measures, with an evolution chart. Values outside the database's ranges are refused with a message ("Altura fora do intervalo").
  - Cronometragem and Testes: times entered as m:ss,d, the best mark shown as "Recorde pessoal", and a group comparison with places.
- Coaches can edit a record and add a new athlete (with the proposed group for their age). Saving over someone else's newer change is refused with "Esta ficha foi alterada por outra pessoa. Recarregue."
- Tests: 126 app tests, 6 tests against the local database, 210 database tests, OSV scan clean.

## 2026-12-11 · Sprint A5: attendance in the phone app

- Tapping a session in Semana opens Presenças: one row per athlete with P · F · J · Pr (present, absent, excused, at a race), and "Todos presentes".
- A running summary ("4 presentes · 1 falta · 1 justificada · 1 em prova") and the number of athletes in the group.
- Without signal, the marks are kept on the phone and shown as "Por enviar (sem rede)" on the screen and in Semana. They are sent when the app returns or the week reloads, oldest first; saving the same session again replaces the waiting copy.
- Coaches can cancel a session with a reason ("piscina fechada") and add an extra session outside the timetable. Times are entered in Lisbon time.
- The Excel export now writes attendance in Portuguese (Presente, Falta, Justificada, Prova), which the import also reads back.
- Tests: 50 app tests and 2 tests against the local database (sign-in; attendance, cancel and extra session as a coach).

## 2026-12-11 · Sprint A4: Semana in the phone app

- After unlocking, the app opens on Semana: the club timetable for the week, today first ("Hoje · quinta-feira"), then the rest of the week.
- Day strip with a dot on days that have training, and arrows to move between weeks.
- Each session shows time, sport colour, group and place. A session in progress shows "Agora", and a cancelled one is struck through with its reason.
- Coaches see their own groups first. "Todos os grupos" shows every group, and coaches without groups (the admin) see all.
- "Hoje" and session days follow Lisbon time and the timetable date, so a phone set to another timezone still shows the club's days.
- Tests: 41 app tests pass.

## 2026-12-11 · Sprint W3: athletes list in the web panel

- New Atletas page listing every person: name, birth year, group, FTP escalão, member, school, status, licence and medical exam.
- Filters: search by name, FTP licence or membership number that ignores accents ("joao" finds "João"); group (including "sem grupo" for members only); member / school; status; and "Só com alertas".
- Filters are kept in the page address, so the dashboard's group cards open the list already filtered.
- Licences and exams that have expired show in red, those expiring within 30 days in amber.
- Tests: 20 unit tests and 8 browser tests pass.

## 2026-12-11 · Sprint A2/A3: app sign-in and biometric lock

- Coaches sign in on the phone with email and password. The first time, the app asks for a new password of at least 10 characters.
- The app locks every time it opens and after 5 minutes in the background, and unlocks only with a fingerprint or face. The phone PIN never unlocks it.
- After 5 failed attempts, or if the phone has no fingerprint or face set up, the coach signs in again with email and password.
- When the admin ends a coach's sessions, the app goes back to sign-in with "A sua sessão terminou. Entre de novo."
- The session key is kept only in the phone's protected storage, tied to the fingerprint or face on phones that support it.
- Tests: 32 unit and widget tests, and a sign-in test against the local database.

## 2026-12-11 · Sprint W2: web dashboard

- The Painel page now shows athletes per group (school athletes, each card links to the list) and the number of members outside the school.
- Shows the last manual export and the latest weekly backup copy.
- Lists licences and medical exams that have expired or expire within 30 days, newest first, each linking to the athlete's record.
- Dates in dd/mm/aaaa and Lisbon time (summer and winter), checked by 12 unit tests and a browser test.

## 2026-12-11 · Security checks: licence scan for web and app

- The dependency licence check now also covers the web panel and the phone app.
- Package licences that the scanner could not read were checked by hand and recorded in `web/osv-scanner.toml` and `app/osv-scanner.toml`, each with its reason.
- Vitest upgraded to 5.1.2 and the PDF screenshot script hardened, so no known vulnerabilities remain.

## 2026-12-11 · Sprint A1: phone app setup

- New `app/` Flutter project (Flutter 3.50.3 stable, Android and iOS), package `pt.gestoratletas.gestor_atletas`.
- **Club setup code**: `decodeSetupCode` reads the web panel's `GA1.` + base64url JSON `{u, k, n}` (padding optional, accents fine); refuses other prefixes, bad data, missing fields and plain `http` except for a local stack. Saved with `ClubStore`; first-run screen "Configurar a aplicação" shows "Código inválido" on a bad code.
- **Lisbon time** without a timezone database (EU summer-time rule), `ptDate` and `ptTime`, so "Hoje" is the club's day anywhere.
- Theme from the wireframe tokens (deep-green app bar, pill buttons, white tab bar).
- CI workflow `app-ci` (checksum-verified Flutter SDK, analyze, tests, debug APK); runbook `docs/runbook/app.md`.
- Tests: 17 (setup code 8, time and format 7, setup screen 2). `flutter analyze`: no issues.
- Docs: coach and admin manuals (pt-PT) added to plan 5; athlete dashboard recorded as the next phase in the spec and plan index.

## 2026-12-11 · Sprint W1: web panel setup and sign-in

- New `web/` project: Next.js 16.5.1 (App Router), `@supabase/ssr`, pinned dependencies; `pnpm audit --prod` clean.
- Sign-in with password then TOTP: QR enrolment on first sign-in, 6-digit code after; "Código inválido" on a wrong code.
- `proxy.ts` (Next 16's middleware) gates every panel page: no session → `/entrar?voltar=<page>`, coach → `/sem-acesso`, admin without TOTP → `/entrar/totp`. Return paths accept only internal pages (no open redirect).
- Panel shell: dark-green sidebar in the wireframe order, club colour from `club_settings`; Painel and Atletas are placeholders until W2/W3.
- Security headers: CSP (`connect-src` = Supabase only, `frame-ancestors 'none'`), nosniff, referrer and permissions policies. No service-role key in the web project.
- CI workflow `web-ci` (audit, typecheck, Vitest, Playwright against local Supabase); `web/vercel.json` (Frankfurt); runbook `docs/runbook/web.md`.
- Tests: 6 unit (return path), 5 end-to-end (enrolment, sign-in to dashboard, wrong code, coach refused, expired session returns to the page).

## 2026-12-11 · Sprint 15: plans for the web panel and the app, Strava note

- **Plan 2, web panel** (`docs/superpowers/plans/2026-12-11-02-web.md`): 7 tasks over sprints W1–W9 (sign-in with TOTP and admin gate, dashboard, athletes, coaches, timetable, import wizard, export/log/settings/season change). Defines the app setup code `GA1.<base64url {u,k,n}>`.
- **Plan 3, app** (`docs/superpowers/plans/2026-12-11-03-app.md`): 9 tasks over sprints A1–A13 (setup code, biometric lock, Semana + Presenças with offline queue, athletes, biometric data, tests and group comparison, alerts/export, PDF report, release builds). Adds attendance status `race` ("Prova") from the wireframes.
- **Strava design note** (`docs/design/2026-12-11-strava-home-training.md`): Strava's API terms let apps show data only to the athlete; coach access is unclear and a paid tier may apply from June 2026. Recommends a private Strava club now, manual entry if needed, and the API only after Strava confirms.
- Sprint plan page published (private link).

## 2026-12-11 · Sprint 14: weekly training timetable

- **Timetable per group** (`training_slots`: ISO weekday, start, duration, segment, location, validity window) with RLS (staff read, own-group write) and audit.
- **Sessions generated from the timetable**: `generate_sessions(from, to)` (idempotent, Europe/Lisbon local time, skips inactive groups/slots, never recreates a cancelled session); nightly cron `generate-sessions` keeps 14 days ahead. `sessions` gain `slot_id`, `slot_date`, `cancelled`.
- Triatlo Viseu timetable from the club letter in `supabase/club/triatlo-viseu-timetable.sql`; loaded on staging (16 slots, 32 sessions).
- Spec revised (EN + PT): timetable moves into phase 1; app opens on **Semana**.
- Wireframes: new web **Horário dos treinos** and app **Semana** screens; attendance opens on a timetable session; tab bar now Semana · Atletas · Testes · Alertas · Exportar. Client PDF rebuilt (40 pages).
- Tests: `17_training_schedule.sql` (16 checks). pgTAP 210/210.
- Tech debt: TD-9 holidays/closures, TD-10 birth years in the club letter vs age ranges.

## 2026-12-11 · Sprint 13: Triatlo Viseu staging installation, hardening, wireframes

- Wireframes restyled to mid-fidelity in the club colours (dark-green web sidebar and app header, cards with depth, pill buttons, coloured status chips); client PDF rebuilt.
- **Staging is live** on Supabase project `kmbeiblxrlvuedkepndz` (eu-central-1):
  - all 17 migrations applied; schema verified identical to local (fingerprint of function code and permissions, columns, policies, views, triggers, enums and the WHO table);
  - Edge Functions `admin-users` and `export-xlsx` deployed;
  - Triatlo Viseu provisioned: open mode, 4 groups with age ranges, season 2027, 11 standard tests, Alavanca = esquélico.
  - The weekly Excel dump was tested end to end (pg_cron/pg_net → function → `exports/weekly/2026-12-11.xlsx`).
- **Cron secret lives only in Vault.** It is generated inside the database and never shown. `export-xlsx` checks it with the new service-role-only RPC `check_cron_secret()`; the `CRON_SECRET` env var is now just a local-dev fallback. `export-xlsx` runs with `verify_jwt = false` (pinned in `config.jsonc`) because pg_net sends no JWT and the function authenticates every request itself.
- **Security fix:** 14 `SECURITY DEFINER` functions were callable without login through the default `PUBLIC` grant. One was `log_event`: anyone could have written fake audit-log entries. That access is now revoked (other roles keep exactly the access they had). New functions are no longer anon-executable by default. 11 plain functions now pin `search_path`. Checked from outside: an anonymous `rpc/log_event` call returns 401.
- **Test fix:** the body-measurement audit test counted the whole table and broke when the local DB had leftover rows; it now counts only its own fixture.
- **Wireframes** (`docs/wireframes/`): 26 clickable low-fidelity screens for the web panel and the iPhone/Android app (Portuguese UI, fictional data only).
- **Tech-debt log** (`docs/tech-debt.md`): the club questions are now tracked defaults (Iniciação 2 9–11, Alavanca esquélico, postcode 30510, the 2008-born member), plus `pg_net` in `public` (accepted) and the wireframe assumptions.
- Tests: pgTAP 194 (2 new files); Deno 18; a full `db reset` from scratch passes.
- Pending: first admin account (create your user in the dashboard, then promote it) and the GitHub secrets for `backup.yml`.

## 2026-12-11 · Sprint 17: WHO IMC categories and PHV
- **IMC for children uses the WHO Growth Reference 2007 (5–19 years).** The official L, M, S tables (168 months × 2 sexes) are stored in `who_bmi_lms`.
  - `bmi_zscore()` calculates the z-score, using the WHO adjustment beyond ±3 SD. It reproduces the WHO table's own SD lines exactly.
  - `bmi_category_who()`: Magreza acentuada (< −3), Magreza (< −2), Normal, Excesso de peso (> +1), Obesidade (> +2).
  - Adults (over 19) get no category.
- **PHV (growth spurt):** `maturity_offset()` uses Moore et al. (2015), as published in Koziel & Malina (2018).
  - Boys use sitting height, girls use height. The result is how many years the athlete is from their growth spurt, and the estimated age at PHV.
  - It is an estimate (about ±0.5 years, less reliable for early or late maturers). It is only calculated from 8 to 18 years (boys) and 8 to 16 (girls).
- The measurements view and the Excel "Medições" sheet now include the IMC z-score, the WHO category, the years from PHV and the estimated age at PHV.
- Docs: the app is now **iPhone and Android** (same Flutter code; Apple Developer account, TestFlight/App Store).
- Tests: 14 new pgTAP tests (184 in total); 18 Deno tests pass; lint is clean.

## 2026-12-11 · Fix: security workflow was red on every run
- OSV-Scanner referenced an action version that doesn't exist (`@v2`). It is now pinned to v2.7.1, and `--allow-no-lockfiles` is added because the Deno code has no lockfile yet.
- Semgrep blocked on 11 findings in our own CI setup:
  - every GitHub Action was referenced by a mutable tag; all are now **pinned to full commit SHAs**, with the version in a comment;
  - Dependabot had no cooldown; it now waits **7 days** before proposing a new release (supply-chain safety).
- Checked locally: Semgrep with the CI rule set gives 0 findings, and actionlint is clean. `backend-ci` was already green.

## 2026-12-11 · Sprint 16: club tests and the "Medições" sheet
- Test units **cm** and **percent** (for CMJ, SJ and asymmetry). The import recognises "cm" and "%".
- `provision-club.ts` creates the club's standard tests from the config (only missing ones; existing tests are never changed) and sets the Alavanca formula.
  - `clubs/triatlo-viseu.json`: 11 tests: Natação 50/100/400/1500 m, Corrida 50/400/1500/3000 m, CMJ and SJ (cm, higher is better), Assimetria MI (%, lower is better).
- **"Medições" sheet** in the Excel export: the import columns (Peso, Altura, Comprimento da perna, Altura sentado 90º, Alavanca manual) plus the calculated IMC, índice córmico, índice esquélico, perna/altura and Alavanca.
- Import of body measurements (`body_measurements`):
  - decimal commas accepted (`40,5`);
  - rows with no values, or with an unknown athlete, are reported;
  - re-importing the same day fills in the gaps without erasing values.
- Tests: 10 new pgTAP (170 in total), plus extended export and provisioning tests (18 Deno). Lint is clean.

## 2026-12-11 · Sprint 15: body measurements (Dados biométricos) and "prova"
- New `body_measurements`: weight (kg), height, leg length, **sitting height at 90º** (cm) and a manual alavanca, one row per athlete per day.
  - Range checks; sitting height and leg length must be below height.
  - Same access rules as test results; every change is audited.
- `v_body_measurements` calculates the indices, so nobody types them:
  - IMC;
  - índice córmico;
  - índice esquélico (Manouvrier);
  - leg ÷ height (leg length is derived as height − sitting height when not measured).
- **"Alavanca" is a club setting** (`club_settings.alavanca_formula`): `esquelico` (default), `perna_altura` or `manual`. Only an admin can change it.
- IMC is shown **without a category**: adult cut-offs ("Excesso de peso", "Obesidade") don't apply to children. Age- and sex-specific references (WHO) are to be decided with the club.
- Attendance status **`race` ("prova")**: the athlete was at a race instead of training. The history import accepts "Prova".
- Tests: 14 new pgTAP tests (160 in total); lint is clean.

## 2026-12-11 · Club data: season and age ranges (Triatlo Viseu)
- The season is the **calendar year (January–December)** (club, 2026-12-11), so the season is `2027` and the change date is 1 January. Ages are the age reached on 31 December, as in the FTP.
- Group age ranges: Iniciação 1 = 6–8, **Iniciação 2 = 9–11** (inferred, to be confirmed), **Formação = 12–13**, **Formação Avançada = 14–19**. These follow from the club's moves of André (2015) to Formação and Inês C. (2013) to Formação Avançada for 2027.
- `clubs/triatlo-viseu.json` updated; provisioning test now expects 4 age rules. Specs (EN and PT) updated, including sócios versus school athletes.
- Dry run on the member list (nothing saved): Iniciação 1 3, Iniciação 2 10, Formação 6, Formação Avançada 17, 1 adult sócio, 1 invalid postcode.

## 2026-12-11 · Sprint 14: sócios and school athletes
- One person record with two flags: **Sócio** (club member, often an adult) and **Escola** (school athlete). A group is required only for school athletes; leaving the school clears the group, and season changes only look at the school.
- Import of a club's member list:
  - "Nome completo" is split into first name and surname(s).
  - "Escola" comes from the column; when blank it is worked out from age (under 18, or matching a group's age range). Adults become sócios without a group.
  - Postcodes are normalised (`3500123` → `3500-123`); invalid ones are reported.
  - New fields: freguesia, concelho, distrito.
  - `import_header_aliases()` lets the web import recognise headers like `nome`, `data_nascimento`, `telemovel`, `codigo_postal`, `ctt_*`.
- "Telefone" becomes **Contacto principal**: the number can be the athlete's, the guardian's or both.
- Dry run on the club's list (nothing saved): 38 rows → 35 children, 2 adult sócios and 1 invalid postcode (`30510`) to fix. All the children currently fall into Iniciação 1 until the other groups' age ranges are known.
- Tests: 5 new pgTAP tests in 11_members_school plus 3 updated import tests (146 in total); 18 Deno tests still pass.

## 2026-12-11 · Sprint 12: club provisioning and runbook
- `scripts/provision-club.ts` sets up a club installation from `clubs/<slug>.json`: settings, mode, edition, colour, groups, age rules, season and the first admin (temporary password, change forced at first login). It is idempotent.
- Validation in Portuguese: group_mode/edition/slug/colour, overlapping age ranges, unknown default group. On an error nothing is written.
- `clubs/triatlo-viseu.json` (open mode, 4 groups, Iniciação 1 ages 6–8, season 2026/27) and `clubs/example.json` (by_group mode).
- `docs/runbook/backend.md`: new club in 6 steps, restore, admin rotation, handover, local development.
- 4 Deno tests (18 in total); CI runs `scripts/` tests too.

## 2026-12-11 · Sprint 10b+11: weekly dump, storage and backups
- Every Sunday at 22:00 the server saves a full Excel export to the private `exports` bucket (`weekly/YYYY-MM-DD.xlsx`) and keeps the last 12.
  - pg_cron job `weekly-dump` calls `export-xlsx` in cron mode with a secret; the URL and secret live in Supabase Vault, so the job does nothing until an installation sets them.
- Private buckets `exports` and `backups`: only an admin with 2FA can read them, and no app or browser can upload to them.
- `db-backup` GitHub Action: weekly `pg_dump` uploaded to `backups/`, keeps 12. It is off until `BACKUP_ENABLED=true` and the secrets are set, and it can also be run by hand.
- Tests: 6 pgTAP (132 in total) and 1 Deno integration test for cron mode (14 in total). actionlint is clean.

## 2026-12-11 · Sprint 10a: Excel export (`export-xlsx`)
- One click exports the whole club to Excel: Atletas, Grupos, Treinadores, Exceções, Presenças, Resultados, Testes, Resultados de testes, Avaliações + Info.
- Same columns and Portuguese headers as the import, so an export can be edited and re-imported; dates as real dates (dd/mm/yyyy), times as `m:ss,d`.
- Scopes: `all`, `own` (coach's groups), `template` (empty import file). Coaches get `all` in open mode (Triatlo Viseu); admins always. Every export is logged.
- File name from the club name (e.g. `triatlo-viseu-all-2026-12-11.xlsx`); never limited by edition.
- Tests: 1 unit (workbook) + 5 integration (13 Deno tests in total).
- Split: weekly automatic dump to storage moves to Sprint 10b/11 (with the storage buckets).

## 2026-12-11 · Sprint 9: coach accounts (`admin-users`)
- `admin-users` function: create / disable / enable / reset_password; admin with TOTP (aal2) only; temp password ≥ 10 chars; no email sent.
- Disable bans the account and revokes all sessions (refresh tokens stop working).
- Fix: profile role now follows `app_metadata.role` set after sign-up (GoTrue writes it after insert) — before, an admin created through the API became a coach.
- `log_event` records the acting admin for service-role calls.
- Tests: 7 Deno integration tests (TOTP enrolment in-test) + 4 pgTAP (126 pgTAP total). CI waits for the functions server and exports keys.
- Local note: in this sandbox the Edge runtime needs the proxy CA (`supabase/functions/.env.local`, gitignored).

## 2026-12-11 · Sprint 8: history import
- Import of past **test results**, **race results**, **attendance** and **assessments**, each with a dry run and an all-or-nothing commit.
- Rows find their athlete by FTP licence or name + date of birth (same accent-proof matching); unknown athletes are errors.
- Portuguese values understood: "Natação", "tempo", "menor", "presente"/"falta"/"justificada", times like `0:45,2` or `1:05:00`.
- Tests named in the file are created once (unit required for a new test); attendance creates one session per group, date and segment.
- `import_columns()` now also defines the columns of these four sheets (used by the export next).
- 12 new pgTAP tests (122 in total).

## 2026-12-11 · Sprint 7: athlete import
- `import_columns('athletes')`: the single list of columns with Portuguese headers, shared by the import template and the Excel export, so export → edit → re-import works.
- `parse_pt_date()`: `05/03/2015` is 5 March; also ISO dates and Excel serial numbers; impossible dates rejected.
- `import_preview()` (dry run) classifies each row as novo / atualizar / erro with reasons: missing name, invalid date or value, duplicate in the file, unknown group, no group.
- Matching by FTP licence, otherwise by name + date of birth ignoring accents, case and extra spaces.
- Group: "Grupo" column, then the club's breakdown list, then (existing athlete) the current group, then the default group (`open`) or the age rule (`by_group`).
- `import_commit()` (admin only): all-or-nothing; refused if any row has an error; empty cells never erase existing data; nothing is deleted; exceptions from the breakdown imported with reason "importado"; logged.
- 18 new pgTAP tests (110 in total).

## 2026-12-11 · Sprint 6: alerts, device reporting, app config
- `v_expiry_alerts`: federation licence or medical exam expired, or expiring within 30 days, for active and injured athletes.
- `report_device()`: the app records which biometric protection each coach's phone uses (strong/weak) and the app version; the admin sees it per coach.
- `password_changed()`: clears the "must change password" flag after the first login.
- `app_config`: latest app version and APK link for the "new version available" banner; only the admin changes it.
- 9 new pgTAP tests (88 in total).

## 2026-12-11 · Sprint 5: performance history, sessions, attendance
- Coach-defined tests (name, segment, unit, lower/higher is better), shared club-wide; only the creator or the admin edits a test; a test with results can be archived, never deleted.
- Test results, coach assessments (1–5 per swim/bike/run/transitions), race results with splits.
- `parse_test_value()`: accepts `1:05.3`, `1:05,3`, `65.3`, `1:02:03`; rejects invalid values such as `1:75`.
- `v_test_bests`: personal best (min or max depending on the test), latest value, number of results.
- Sessions and attendance (present / absent / excused), now in phase 1.
- Everything follows the group mode and is recorded in the change log.
- 20 new pgTAP tests (79 in total).

## 2026-12-11 · Sprint 4: age rules, exceptions, season change
- Seasons with a reference year for ages (seeded: 2026/27, reference year 2026, change date 1 September).
- Group age rules (overlaps rejected by the database); seeded: Iniciação 1 = ages 6–8 (the other groups' ranges are still waiting on the club). FTP escalões table (informational, empty until the club fills it in).
- Exceptions ("keep in group" / "place in group X") with a mandatory reason; one active exception per athlete.
- `season_change_preview()` lists `move`, `exception` (for review, with reason) and `no_rule` (never moved).
- `apply_season_change()` (admin only) applies moves and new exceptions in one transaction, or nothing at all; logged.
- In `open` mode (Triatlo Viseu) the season change is switched off.
- 14 new pgTAP tests (59 in total).

## 2026-12-11 · Sprint 3: change log, medical notes, anonymisation
- Change log (`audit_log`): every insert/update/delete on athletes, private data, medical notes and coach ↔ group links, with who and when. Only the admin (with two-factor) can read it; nobody can write it directly.
- Medical note text is never copied into the change log.
- `get_medical_notes()`: any coach can read them; in `by_group` mode a read from another group is logged. In `open` mode nothing is logged.
- `anonymise_athlete()` (admin only, GDPR): replaces the name, keeps the birth year only, clears contacts, guardian, licence and notes, deletes private and medical data, keeps performance and attendance history; logged.
- 15 new pgTAP tests (45 in total).

## 2026-12-11 · Sprint 2: core schema and access rules
- Tables: groups, club settings (name, logo, colours, edition, group mode, default group), profiles, coach ↔ group links, athletes, athlete private data, athlete medical notes.
- Access rules (RLS) in both group modes:
  - `open` (Triatlo Viseu): every active coach reads and edits all athletes, including another group's; group changes allowed; athletes without a group go to the default group.
  - `by_group`: coaches read all groups but edit only their own; NIF/address/emails and medical table hidden from other groups; only the admin changes an athlete's group.
- Admin rights need two-factor (TOTP): an admin signed in with a password only is treated as a coach.
- Only the vendor can change the edition (free/pro). Deleting athletes is admin-only. Anonymous access is refused.
- 30 pgTAP tests.

## 2026-12-11 · Sprint 1: tooling
- Supabase project initialised: signups disabled, TOTP MFA enabled.
- First migration: extensions `pg_cron`, `pg_net`, `unaccent`, `btree_gist`.
- CI workflow: database tests (pgTAP) and Edge Function tests.
- Security scanning in CI: OSV-Scanner (dependency vulnerabilities + licence allow-list), Semgrep (static analysis), gitleaks (secrets), Supabase database lints, Dependabot.
- Testing and security strategy: `docs/testing.md`.
- README, changelog, features and sprint plan.

## 2026-12-10/11 · Design and planning
- Design approved by the club, then revised after feedback: `open` group mode for Triatlo Viseu, attendance in phase 1, simple profile (to follow the club's draft).
- Product model: sold as software, one installation per club, free edition now with paid features later.
- Backend implementation plan (13 tasks) and club-facing PDF.
