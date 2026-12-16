# Triatlo Viseu (Associação Os Infantes de Viseu) — Athlete Management App: Design

Date: 2026-12-10 · Status: **approved 2026-12-10; revised 2026-12-11 after club feedback** (configurable group mode, attendance in phase 1, profile to follow the club's draft)

## 1. Intent and why

The club needs one place to keep its athlete profiles, replacing scattered spreadsheets and messages. Three coaches each run a different training group; each should manage their own athletes from their phone, quickly and securely. The club must always be able to get all of its data out as an Excel file, so it is never locked into the app.

Success looks like: every athlete is in the system (bulk-imported, not retyped), each coach uses the app weekly for their group, and the admin can produce a complete Excel dump in one click at any time.

## 2. Requirements from the club (mandatory)

1. **3 coaches, 4 groups.** Iniciação 1 and Iniciação 2 share one coach; Formação and Formação Avançada each have their own.
2. **Biometric authentication** in the mobile app.
3. **Backend dump to Excel.**
4. **Android app delivered as an APK.** *Revised 2026-12-11 (user): **iPhone and Android** from the same Flutter code. iOS needs an Apple Developer account (€99/year, in the club's name at go-live), builds on macOS cloud runners, and distribution through TestFlight / App Store (Apple doesn't allow APK-style sideloading).*
5. **Web admin panel on Vercel**, alongside the app.
6. **Import of existing athletes** (bulk).
7. **History of each athlete's capability and performance**, with tests defined by the coaches.

Everything else below is proposed by Claude and marked *(proposal)*. The club can strike or change it.

## 3. Goals, non-goals, anti-goals

**Goals**
- Coaches manage their own group's athletes on Android, unlocked by fingerprint/face.
- An admin manages everything from a web panel: groups, coaches, athletes, import, export.
- Full Excel export on demand plus an automatic weekly dump.
- Bulk import of the existing athlete list from Excel/CSV.
- GDPR-appropriate handling of personal data, including minors.

**Non-goals (v1)**
- Athletes logging in themselves (coach/admin only in v1).
- ~~Training timetable~~ *Revised 2026-12-11: now in phase 1 (club request), see §Training timetable.*
- Training plan authoring and Strava/Garmin sync (planned for phase 3, see §13a), payments/membership fees, chat.
- Google Play Store publication (APK sideload in v1; Play internal testing can come later).
- iOS build (Flutter keeps it possible later, but not built or tested in v1).
- Full offline editing.

**Anti-goals (would be a failure even if it "works")**
- A coach can change athletes outside their group, or see another group's administrative personal data (NIF, address, emails).
- Club data that can't be got out (export missing fields or not openable in Excel).
- Import that silently duplicates or overwrites athletes.
- Coaches find logging in slower than the WhatsApp/spreadsheet they use today.

## 4. Approaches considered

| Approach | Trade-off | Verdict |
|---|---|---|
| **A. Flutter app + Supabase backend + Next.js admin on Vercel** | One Postgres DB with row-level security enforcing group privacy; EU hosting; easy xlsx generation; Flutter builds APK (and iOS later). Free Supabase tier pauses after ~1 week idle (mitigate with a keep-alive or $25/mo Pro). | **Chosen** |
| B. Native Kotlin + Firebase | Android-only; Firestore's document model is awkward to flatten into Excel sheets and to enforce per-group rules cleanly. | Rejected |
| C. Phone-only app with local storage | No shared data between coaches, no backend to dump. Fails requirements 1 and 3. | Rejected |

The club chose A, and added Vercel for the admin panel and an import feature.

## 5. Architecture

```
 Android app (Flutter)  ─┐
                         ├──►  Supabase (EU region)
 Web admin (Next.js,     │      • Postgres + Row-Level Security
 hosted on Vercel)      ─┘      • Auth (email + password)
                                • Edge Functions: export-xlsx, import-athletes
                                • Storage: private "exports" bucket
                                • pg_cron: weekly dump + keep-alive
```

- **Supabase** is the single source of truth. All access rules live in the database (RLS), not in app code, so both clients get the same protection.
- **Mobile app**: Flutter, Android **and iOS** targets (Face ID / Touch ID via `local_auth` on iPhone), `supabase_flutter`, `local_auth`, `flutter_secure_storage`.
- **Web panel**: Next.js (App Router) on Vercel, `@supabase/ssr`. Admins see everything; coaches (since 2026-12-15) see the athletes and the training schedule, with the same 2-step code.
- **Excel**: generated server-side in an Edge Function (SheetJS / `exceljs`), so the output is identical whether triggered from web, app or schedule.

## 6. Roles and permissions

### 6.0 Group mode (configurable at backend level, revised 2026-12-11)
Club feedback: groups would cause confusion at season transitions, and with only 3 coaches there is no problem in every coach creating and changing all data. The developer wants the group features kept for other clubs. So the backend has a per-installation setting, `club_settings.group_mode`:

| | **`open`** (Triatlo Viseu) | **`by_group`** (other clubs) |
|---|---|---|
| Coaches view | all athletes, all fields | all athletes; NIF/address/emails only for own groups |
| Coaches create/edit | all athletes, all data | own groups only |
| Change an athlete's group | any coach | admin only |
| Groups | optional labels to filter lists; a default group is used when none is given | mandatory, age rules, exceptions |
| Season change screen and exceptions | off | on (rest of §6) |
| Logging cross-group medical-note reads | off (no "other group") | on |

- Admin-only actions are the same in both modes: coach accounts, import, full export, delete/anonymise, audit log, settings.
- Each club runs its **own installation** (own Supabase project, app build and web deployment) with its own settings *(Claude's call: complete data separation between clubs, €0 per club; a shared multi-club system can come later)*.
- The rest of §6 describes `by_group` mode.

### 6.1 Product model (2026-12-11)
- The system is **sold as software to clubs and associations**, Triatlo Viseu being the first. **Each club gets its own installation**: its own Supabase project, web panel deployment and settings, so clubs' data is fully separate. A shared multi-club (SaaS) version can come later.
- **Editions:** `free` now. Paid top-end features come later and are unlocked per installation by an `edition` setting (`free` | `pro`). Candidates: phase 3 training planning, device sync, custom branding. **Data export to Excel is free in every edition**, so a club is never locked in.
- **Nothing club-specific is hardcoded.** Club name, logo, colours, group mode, edition, groups and age rules live in `club_settings` and are loaded per installation by a provisioning script. The same migrations and code install any club.
- **One Android app for every club** *(Claude's call, detailed in the app plan)*: on first launch the coach scans a QR code or enters a setup code from their club's web panel, which points the app at that club's backend and loads its name and colours. One app can later go on the Play Store without a build per club.
- Each installation belongs to its club: during development the developer holds the accounts, and at go-live they are transferred to the club (§12).


| Role | Where | Can |
|---|---|---|
| **Admin** *(proposal: club direction, 1–2 people)* | Web panel (and app) | Everything: all groups, coach accounts, move athletes between groups, import, full export, delete/anonymise athletes, see audit log |
| **Coach** (3) | App (web read-only optional) | **Own group(s):** view/create/edit athletes, attendance and results. **Other groups:** read-only, including medical notes and emergency contacts; administrative data hidden (club decision). Export **their own group(s)** |

- Coaches and groups are **many-to-many** (`coach_groups`): the Iniciação coach has two groups; a group can have several coaches (e.g. an assistant later). "Own group" everywhere below means any group the coach is assigned to.
- **Cross-group visibility** (club decision 2026-12-10): coaches can see athletes of the other groups but not change them. **Safety data is visible to every coach** (club decision 2026-12-10: sessions change and a coach may take another group's athletes): medical notes, emergency contact, and guardian name + phone. **Hidden from other groups' coaches** *(Claude's call, data minimisation: not needed to run a session)*: NIF, address, athlete and guardian emails. Those fields live in a separate `athlete_private` table with own-group + admin RLS.
- When a coach opens the medical notes of an athlete outside their group, it is written to the audit log *(Claude's call: medical data is special-category under GDPR, so cross-group access should be traceable)*. The coach is not blocked or warned. Other groups' attendance and race results are visible read-only.
- **Every school athlete belongs to exactly one group** (club decision: there are no athletes without a group). *Revised 2026-12-11:* the club's list also holds **sócios** (members, often adults) who are not in the school; a person has the flags `is_member` and `in_school`, and `group_id` is required only when `in_school`; inactive athletes keep their group with status *inactive*. Joint sessions across groups are out of scope for v1.
- **The 4 training groups** (club letter, 2026 season): **Iniciação 1** (Benjamins born 2018–2020), **Iniciação 2** (Benjamins born 2017 + the rest of the Iniciação age group), **Formação**, **Formação Avançada**. Group names are editable by the admin.
- **Groups are defined by age, every group including Formação → Formação Avançada** (club decision). Each group has an **age rule: min/max age reached during the season's calendar year** (e.g. Iniciação 1 = ages 6–8). Rules are relative ages, not birth years, so they roll forward each season without editing. FTP escalões are also computed and shown on the profile for information, but group assignment uses the group age rules. **Triatlo Viseu ranges (club, 2026-12-11): Iniciação 1 = 6–8, Iniciação 2 = 9–11 (inferred to fill the gap, to confirm), Formação = 12–13, Formação Avançada = 14–19** (aligned with FTP Iniciados 12 and Juvenis 14).
- **Season**: group changes happen at the end of the competitive season. The **season change date is configurable per club** (generic default 1 September). **Triatlo Viseu: the season is the calendar year, January–December** (club, 2026-12-11), so the change date is 1 January and the season name is the year (e.g. 2027); ages are the age reached on 31 December, as in the FTP.
- **Exceptions** (club: some children aren't ready for their age group): the admin can set an exception on an athlete: **keep in current group** or **place in group X**, with a mandatory short reason. An exception stays in force until removed and overrides the age rule.
- **Group changes are semi-automatic, started by the admin** (club offered either; Claude's call: semi-automatic, so no child is moved without the admin seeing it):
  1. From the season change date, the web dashboard shows "N athletes change group". The admin can also open the screen at any time.
  2. The **"Mudanças de grupo" screen** lists every athlete whose age rule now points to a different group: current → proposed group, with the reason (age).
  3. Athletes with an **exception** appear in their own section flagged "exceção da época anterior", with the reason, **unticked by default**, so each exception is reviewed every season but never applied silently. The admin can keep, change or remove the exception there.
  4. Normal moves are ticked by default; the admin can untick any (which creates an exception, asking for a reason).
  5. On confirm, all moves apply in one transaction, are written to the audit log, and the affected coaches see the change straight away. A summary is downloadable as Excel.
  - Fully automatic moves (a scheduled job on the season change date) can be switched on later with the same logic; off in v1.
- Manual moves between groups are admin-only: it prevents coaches "pulling" athletes between groups.
- Enforced by RLS policies keyed on `auth.uid()` → `coach_groups`, plus `profiles.role = 'admin'`.

## 7. Authentication

**Mobile (mandatory biometrics)**
1. First use: the coach signs in with email + password. The club has no email domain, so **the admin creates the account in the web panel with a temporary password**, gives it to the coach in person, and the app forces a password change at first login. No emails are sent by the system in v1.
2. The app then requires biometric enrolment on the device. **Broad device support** (club decision: coaches' phones unknown): any enrolled biometric is accepted, fingerprint or face, strong or weak.
   - If the device has a **strong (Class 3)** biometric, the Supabase refresh token is encrypted with a Keystore key that needs biometric authentication, so it is cryptographically bound to the biometric.
   - If the device only has a **weak (Class 2)** biometric, such as most face unlock, the token is still stored Keystore-encrypted, but the biometric prompt acts as an app gate, not a key unlock. This is accepted as a trade-off for device coverage.
   - The app records which mode each device uses (shown to the admin per coach), so the club can see who has the weaker protection.
3. Every app open, and on return after **5 minutes** in background *(proposal)*, shows the biometric prompt. No biometric = no access.
4. Fallback: if biometrics fail 5× or the device has none enrolled, the user must sign in again with email + password; the app does not unlock with just a device PIN.
5. Logout or admin disabling the coach revokes the session server-side.

**Web admin**
- Email + password plus **TOTP two-factor** (Supabase MFA) for admin accounts *(Claude's call: the biometric requirement applies to the mobile app)*. Browser passkeys are a possible later upgrade.

## 8. Data model (core)

- `groups` — id, name, description, active
- `group_age_rules` — group, min age, max age (age reached in the season's calendar year)
- `escaloes` — FTP escalão name, min/max age, order (informational, admin-editable)
- `group_exceptions` — athlete, type (keep / place in group X), target group, reason, set by/at, active
- `seasons` — name (e.g. 2026/27), change date
- `profiles` — user id, name, email, role (`admin` | `coach`), active
- `coach_groups` — user id ↔ group id (many-to-many)
- `club_settings` — single row: club name, `group_mode` (`open` | `by_group`), default group
- `athletes` *(profile fields provisional: they will be adjusted to the club's own draft with tabs, 2026-12-11)*
  - identity: first/last name, date of birth, sex, NIF *(optional)*, photo *(optional)*
  - contact: phone, email, address, postal code, locality
  - club: group_id, status (active / inactive / injured), join date, membership number
  - federation: **FTP licence number** (Federação de Triatlo de Portugal), licence expiry date
  - medical: medical exam (EMD) expiry date, medical notes (restricted), emergency contact name/phone
  - *`athlete_private` (own group + admin only): NIF, address, athlete email, guardian email. Medical notes, emergency contact and guardian name/phone stay on `athletes`, readable by all coaches.*
  - minors: guardian name, phone, email, relationship
  - consent: data-processing consent date, photo/image consent (yes/no), consent given by (self/guardian)
  - sport: swim/bike/run level (1–5 or text), equipment notes, general notes
  - audit: created/updated at/by
- `training_slots` — weekly timetable: group, ISO weekday, start time, duration, segment, location, active, valid from/to *(added 2026-12-11)*
- `sessions` — group, date/time, segment, duration, location, notes, `slot_id` + `slot_date` when generated from the timetable, `cancelled`; extra sessions are still created by the coach
- `attendance` — session × athlete, status (present / absent / excused)
- `tests` — name, segment, unit, better (lower/higher), description, target groups, created by, archived
- `test_results` — test, athlete, date, value, notes, recorded by
- `assessments` — athlete, date, segment, score 1–5, comment, coach
- `race_results` — athlete, date, event name, distance (sprint/olympic/…/other), category, overall time, splits (swim/T1/bike/T2/run), position overall/category, notes
- `audit_log` — who changed what, when (insert/update/delete on athletes, group moves, exports, imports)

## 9. Features

**Phasing** *(Claude's call)*: **Phase 1** = auth, athlete profiles, groups/coaches, alerts, export, weekly dump, **performance history (tests, assessments, charts)**, **attendance recording** (moved from phase 2: the club liked it, 2026-12-11), and **import of all existing data, including historical attendance and race results**. **Phase 2** = the app screen for recording new race results.

### Mobile app (coach) *(screens in Portuguese, pt-PT)*
1. **Lock screen**: biometric prompt.
2. **My group(s)**: searchable athlete list (a tab per group for the Iniciação coach) with status chips and ⚠ alerts (licence/medical expiring ≤30 days or expired). A group switcher shows **other groups read-only** (no edit buttons; medical notes and emergency/guardian phones shown with tap-to-call; NIF, address and emails hidden).
3. **Athlete profile**: view/edit all fields; tap-to-call athlete, guardian and emergency contact.
4. **Performance**: record test results (single or batch for a group), record assessments, create tests; Performance tab on each profile; group comparison.
5. **Add athlete** to an own group (group proposed from age, coach can choose another own group).
6. **Attendance** *(phase 1)*: the app opens on **Semana** (this week's sessions from the timetable, today's on top); one tap opens today's session with the group listed, then tick athletes present. An extra session outside the timetable can still be created in two taps.
7. **Training timetable** *(phase 1, added 2026-12-11)*: the admin (or the group's coach) keeps a weekly timetable per group (day, start–end, segment, location), seeded from the club letter. Every night the system creates the sessions of the next 14 days (idempotent; a cancelled session is never recreated). Coaches cancel a session (pool closed, race) or add an extra one; changing the timetable never touches past sessions. Holidays: cancel session by session for now (TD-9).
7. **Race results** *(phase 2)*: add a result to an athlete.
8. **Alerts**: list of expiring licences/medicals in my group.
9. **Export my group(s)** to Excel (opens/shares the .xlsx).

### Performance history (club requirement, phase 1)
Each athlete has a history of capability and performance, built from three sources:

1. **Control tests, defined by coaches** (club decision).
   - Any coach can create a test: name (e.g. "50 m livres"), segment (Natação / Ciclismo / Corrida / Transições / Outro), unit (time mm:ss.d, distance m, repetitions, points), whether lower or higher is better, optional description/protocol, and optional target groups.
   - The test catalogue is **shared club-wide** *(Claude's call)*, so all coaches can reuse each other's tests and results stay comparable across groups. Only the creator or an admin can edit a test; a test that has results can be archived but not deleted.
   - Coaches record results for athletes in their own groups: date, value, optional notes. **Batch entry** for a whole group on a test day: pick test + group, then type one value per athlete.
2. **Coach assessments** *(Claude's call)*: per athlete, per segment (Natação, Ciclismo, Corrida, Transições), a 1–5 score plus a comment, recorded whenever the coach chooses (suggested: once per term). Shows how capability evolves beyond raw times.
3. **Race results** (already in the model).

**Where it shows**
- App, athlete profile → **"Performance" tab**: per test, a chart and list over time with personal best highlighted; assessment scores over time per segment; race results.
- App/web → **group comparison**: pick a test and a group, see all athletes' latest and best results.
- **Season change screen**: each proposed move and each exception shows the athlete's latest test results and assessments, so exception decisions rest on data.
- Visibility follows the profile rule: own groups record; other groups read-only.

### Web admin panel (Vercel)
1. Dashboard: athlete counts per group, expiring documents, last export/backup time.
2. Athletes: table across all groups, filters, edit, **move between groups**, deactivate, GDPR delete/anonymise.
3. Groups & coaches: create/rename groups, age rules, assign coaches to one or more groups, create/disable coach accounts.
4. **Season change** ("Mudanças de grupo") and **exceptions** list (§6).
5. **Import** (below).
6. **Export** (below), including history of automatic dumps.
7. Audit log viewer.

### Import (mandatory)
**What the club has** (club decision): one spreadsheet containing all athletes, plus historical attendance and race results. It must be **split across the 4 groups**; the club will supply the athlete → group breakdown. That breakdown is pending, so the importer must accept the group either as a column in the file or as a separate athlete → group list uploaded alongside it.

Import runs in order: **athletes → attendance → race results → test results / assessments** (the last only if the club's file has such history; tests found in the file are created in the catalogue), because the history rows refer to athletes already imported. Attendance and result rows are linked to athletes by licence number, or by name + date of birth. History rows that match no athlete are reported as errors and not imported.

- In the web panel, the admin uploads **.xlsx or .csv**; a workbook with several sheets can be imported sheet by sheet.
- A **downloadable template** is provided, with the same columns as the "Atletas" sheet of the export, so export → edit in Excel → re-import works round-trip.
- Flexible column mapping screen if the club's existing sheet has different headers (auto-match by header name, admin confirms).
- **Dry run first**: preview table showing each row as *New* / *Update* / *Error* with reasons (missing name, bad date, unknown group, duplicate in file).
- **Matching** to avoid duplicates: by FTP licence number if present, otherwise by first name + last name + date of birth.
- Updates only overwrite fields that are non-empty in the file *(proposal)*; nothing is deleted by import.
- Group assignment, in priority order: a "Grupo" column, a separate athlete → group list (the club's breakdown), or **automatically from the group age rules** (exceptions in the breakdown are imported as exceptions with reason "imported"). A row whose group cannot be determined (no group given and no date of birth) is an **error** and blocks the commit, because every athlete must have a group.
- Commit is all-or-nothing (single transaction), recorded in the audit log with a row count.

### Excel dump (mandatory)
- Edge Function `export-xlsx` builds one workbook with sheets: **Atletas, Grupos, Treinadores, Exceções, Presenças, Resultados, Testes, Resultados de testes, Avaliações**, plus an "Info" sheet with export date and the exporter's name.
- Columns are human-readable Portuguese headers; dates are real Excel dates; one row per record.
- Triggers:
  - **On demand** in the web panel (all data) and the app (coach: own group; admin: all).
  - **Automatic weekly dump** *(proposal: Sundays 23:00 Lisbon time)* via pg_cron. It is saved to a private Storage bucket and the last 12 are kept *(proposal)*. No email (no club domain); the admin downloads dumps from the panel.
- Coach exports are restricted by the same RLS, so a coach's file contains only their group.

## 10. Privacy and GDPR
- Supabase project in an **EU region** (Frankfurt or Paris).
- Data minimisation: NIF, address and emails are visible to the athlete's own group coach and admins only. Medical notes and emergency/guardian phone are visible to all coaches for safety, and cross-group opening of medical notes is logged. NIF optional.
- The consent text given to athletes/guardians must state that **all club coaches** can see medical notes and emergency contacts. The club adapts its consent form before go-live.
- Consent fields recorded per athlete; for under-18s, consent is given by the guardian.
- Right to erasure: admin can delete or anonymise an athlete (keeps anonymised attendance/results statistics).
- Exports contain personal data. The weekly dumps live in a private bucket and links expire. A note in the panel reminds the admin to store downloaded files safely.
- Audit log for changes, imports and exports.

## 11. Testing strategy
1. **Database / RLS tests** (SQL test scripts run against a local Supabase via CLI): the coach of group A **can select** group B athletes but **cannot insert/update/delete** them, **can read** group B's medical notes and emergency contacts (and that read of medical notes is audit-logged), **cannot select** group B's `athlete_private` rows, the admin can do everything; an anonymous user gets nothing. These are the most important tests.
2. **Performance logic tests**: personal best respects lower/higher-is-better; a coach can record results only for own-group athletes; archived tests keep results.
3. **Edge Function tests**: export produces a valid xlsx with the expected sheets/columns, and a coach-triggered export is group-limited. Import dry run classifies New/Update/Error correctly, matching works, and commit is atomic.
4. **Flutter**: unit tests for models/validation, widget tests for the main screens, and the biometric lock flow tested with a mocked `local_auth`.
5. **Web**: Playwright end-to-end tests for login + MFA, import (dry run → commit), export download, and moving an athlete between groups.
6. **Real-device testing**: the APK is installed on at least two Android phones (one fingerprint, one face unlock) to check biometrics, background re-lock and session revocation.
7. **User acceptance test with the 3 coaches (4 groups) + admin**: import the real athlete list into a staging project, each coach runs a scripted checklist for one week (find athlete, edit, create a test, batch-record results, assessment, export), feedback is collected, then the go-live import into production.
8. **Environments**: `staging` and `production` Supabase projects; Vercel preview deployments per change.

## 12. Delivery
**Ownership and handover** (club decision): during development the developer owns the Supabase organisation, the Vercel project, the GitHub repo and the APK signing keystore. At production go-live they are **transferred to the club**:
- Supabase: transfer the project to a club-owned organisation.
- Vercel: transfer the project to a club-owned account/team.
- Hand over the keystore file + passwords and the repo, with a short runbook (how to build a release, rotate admin, restore a backup).
- A handover checklist is part of the plan and is ticked off before go-live.
- Release APK signed with a club keystore (kept safe; losing it blocks future updates). It is shared to coaches via a link (Supabase Storage or Google Drive) with install instructions.
- The app shows its version and, *(proposal)*, a "new version available" banner when the server reports a newer build.
- Web panel at a Vercel URL (custom domain optional, e.g. `admin.<club domain>`).

## 13. Constraints
- Club budget: aim for **€0/month** (Supabase free + Vercel hobby).
- Idle pause: a pg_cron job inside the database probably does not count as activity, so a **Vercel Cron job pings the Supabase API daily** *(Claude's call)*.
- Backups: the free tier has no automatic database backups, so a **weekly GitHub Actions `pg_dump`** goes to private storage alongside the Excel dump *(Claude's call)*.
- Email: no club domain, so the system sends no email in v1 (temporary passwords set by the admin, dumps downloaded from the panel). If the club gets a domain later, invites and dump emails can be added with a custom SMTP provider.
- SMS: no phone-number sign-in and no SMS gateway (decided 2026-12-11). Sign-in stays email + password, with biometric unlock on the phone and TOTP for the admin; nothing is sent by SMS.
- Coaches' Android versions: target Android 8.0+ (API 26).
- Portuguese (pt-PT) UI; code and docs in English.

## 13a. Roadmap: phase 3, training planning (TrainingPeaks-like)

- **Athlete dashboard** *(requested 2026-12-11, next phase)*: each athlete, or the guardian for a minor, opens their own page: attendance, measurements and growth curve, test bests with charts, race results and the week's plan. Same backend and RLS, with an `athlete`/`guardian` role limited to their own rows. To be designed with the club (brainstorm) after go-live.
Club idea for a later phase, **not designed or built now**. It gets its own design round when its turn comes. Outline only:
- **Workout builder**: coaches create structured workouts (warm-up / sets / cool-down, by time, distance, pace, HR or RPE) and a workout library.
- **Training calendar** per group and per athlete: drag workouts onto days; group plans with individual tweaks.
- **Athlete / guardian access**: athletes, or guardians for minors, see their plan and mark sessions done with RPE and comments. This needs athlete accounts and a consent review, a significant change from v1 (coach-only).
- **Device sync**: completed workouts imported from Garmin / Strava / Apple Health. These APIs need developer approval from each vendor.
- **Load and progress**: weekly volume per segment and training load trends, linked to the v1 performance history.

**What v1 does now so phase 3 fits without rework** *(Claude's call)*:
- `sessions` keep a segment and duration, so planned workouts can attach to them later.
- Users are modelled with roles (`profiles.role`), so an `athlete` / `guardian` role can be added without restructuring auth.
- Test results and assessments keep dates and units consistent, so they can feed load and progress charts.

## 14. Left to the builder
- Exact Flutter state management, folder structure, and UI component library (Material 3 assumed).
- Choice of xlsx library in the Edge Function.
- Table/column naming, migrations layout, CI setup (GitHub Actions suggested).
- Visual styling (club colours/logo to be supplied by the club; neutral defaults until then).

## 15. Club decisions (answered 2026-12-10)
1. **Coaches' phones**: unknown, so support broadly. Strong biometrics bind the login key; weak face unlock is accepted as an app gate (§7).
2. **Existing data**: one file with everything, including historical attendance and results; it must be split across the 4 groups using a breakdown the club will supply (§9 Import). *Still pending: the file itself, the breakdown, and the age ranges of each group.*
3. **Email domain**: none, so no system email; admin sets temporary passwords (§7).
4. **Ownership**: the developer holds all accounts and keys during development and transfers them to the club at production (§12).
5. **No athletes without a group** (2026-12-10).
6. **Coaches see other groups read-only** (2026-12-10), §6.
7. **Group changes by age**: automatic or semi-automatic started by the admin; semi-automatic chosen for v1, at the end of the competitive season (§6).
8. **4 groups, 3 coaches**: Iniciação 1 + 2 share one coach (§6).
9. **Formação → Formação Avançada is by age** (§6).
10. **Exceptions** for children not ready for their age group (§6).
11. **Club identity**: Triatlo Viseu / Associação Os Infantes de Viseu, from the club letter *(Claude's call, confirm)*.
12. **Performance history** per athlete; tests defined by coaches (§9).
13. **Phase 3 training planning** added to the roadmap only (§13a).
14. ~~No training timetable for now~~ **Revised 2026-12-11: weekly timetable per group, sessions generated two weeks ahead** (club request).
15. **Group mode configurable at backend level** (2026-12-11): Triatlo Viseu runs `open` mode; `by_group` stays available for other clubs (§6.0).
16. **Attendance recording moves to phase 1** (2026-12-11).
17. **Simple athlete profile**: the club sends its draft with tabs; fields are adjusted then (2026-12-11).
18. **Sold as software, one installation per club, free edition now with paid features later** (2026-12-11), §6.1.

## 16. Documents
- This document (English) is for the developer.
- A Portuguese (pt-PT) version for the club: `2026-12-10-ctviseu-athlete-app-design.pt.md`.
