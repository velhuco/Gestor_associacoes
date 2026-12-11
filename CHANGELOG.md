# Changelog

One entry per sprint (8-minute time box). Newest first.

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
