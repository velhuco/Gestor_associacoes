# Changelog

One entry per sprint (8-minute time box). Newest first.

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
