# Tech debt and open decisions

Decisions taken with a default so work can continue. Each needs confirming (usually with the club) before go-live (plan 5).
Status: **open** until confirmed, then move to "Closed" with the date and who confirmed.

## Open

| # | Item | Default in use | Needs | Where it lives |
|---|------|----------------|-------|----------------|
| TD-4 | Member born 2008 | Treated as school athlete (age 19 in 2027 → Formação Avançada 14–19) | Club confirms: school athlete or adult sócio only | Import: "Escola" column overrides |
| TD-5 | `pg_net` installed in schema `public` (security advisor WARN) | Accepted: the extension can't be moved with `ALTER EXTENSION … SET SCHEMA`; it only exposes functions that need `net` privileges | Revisit if Supabase supports relocating it, or recreate in `extensions` at go-live on a fresh project | `20261210000100_extensions.sql` |
| TD-6 | Wireframe assumptions (see `docs/wireframes/index.html`) | PDF report generated on device; setup code format; bulk actions on athlete list; "Cronometragem" = race results | Club review of the wireframes | `docs/wireframes/` |
| TD-7 | Wireframe import option "exclude rows with errors and save the rest" | Not in the spec (spec: any error blocks the commit). Shown only in the wireframe | Decide before plan 2 | `docs/wireframes/web/importar-3-previsao.html` |

## Closed

| # | Item | Decision | Closed |
|---|------|----------|--------|
| TD-1 | Iniciação 2 age range | 9–11 (as configured) | 2026-12-16, Ricardo |
| TD-2 | "Alavanca" formula | `manual`: the club enters it by hand (`clubs/triatlo-viseu.json`) | 2026-12-16, Ricardo |
| TD-3 | Member list postcode | Format `xxxx-xxx`; when missing or invalid, use `3500-000` in the file before the real import | 2026-12-16, Ricardo |
| TD-11 | Revocation window | `jwt_expiry` 900 s in `supabase/config.jsonc`; set the same on each project (Auth → Sessions / JWT expiry). App and panel refresh silently (app re-stores the rotated refresh token) | 2026-12-16, go-live plan |
| TD-12 | Bulk export alert | Dashboard banner when a person exports more than 3 times in 24 h or between 23:00 and 07:00 Lisbon (`web/lib/export-alerts.ts`) | 2026-12-16, go-live plan |
| TD-10 | Timetable group assignment | Follows TD-1: Iniciação 2 is 9–11, not only 2017 | 2026-12-16, Ricardo |
| TD-8 | Brand colour | Logo green `#98c43b` (config and production `club_settings`) | 2026-12-16, Ricardo |
| TD-9 | Holidays / closures | Per-session cancel for now. Ricardo would also like cancelling a block of days: a follow-up feature after go-live | 2026-12-16, Ricardo |
