# Tech debt and open decisions

Decisions taken with a default so work can continue. Each needs confirming (usually with the club) before go-live (plan 5).
Status: **open** until confirmed, then move to "Closed" with the date and who confirmed.

## Open

| # | Item | Default in use | Needs | Where it lives |
|---|------|----------------|-------|----------------|
| TD-1 | Iniciação 2 age range | 9–11 (inferred between Iniciação 1 6–8 and Formação 12–13) | Club confirms | `clubs/triatlo-viseu.json`, staging `group_age_rules` |
| TD-2 | "Alavanca" formula | `esquelico` (Manouvrier skeletal index: (height − sitting height) / sitting height × 100) | Club picks esquelico / perna_altura / manual | `club_settings.alavanca_formula` (changeable in settings, no migration) |
| TD-3 | Member list: postcode "30510" | Kept as typed. The import rejects it ("Código postal inválido"), so the row must be fixed in the file before the real import | Club gives the correct postcode | Club's member file (not in git) |
| TD-4 | Member born 2008 | Treated as school athlete (age 19 in 2027 → Formação Avançada 14–19) | Club confirms: school athlete or adult sócio only | Import: "Escola" column overrides |
| TD-5 | `pg_net` installed in schema `public` (security advisor WARN) | Accepted: the extension can't be moved with `ALTER EXTENSION … SET SCHEMA`; it only exposes functions that need `net` privileges | Revisit if Supabase supports relocating it, or recreate in `extensions` at go-live on a fresh project | `20261210000100_extensions.sql` |
| TD-6 | Wireframe assumptions (see `docs/wireframes/index.html`) | PDF report generated on device; setup code format; bulk actions on athlete list; "Cronometragem" = race results | Club review of the wireframes | `docs/wireframes/` |
| TD-7 | Wireframe import option "exclude rows with errors and save the rest" | Not in the spec (spec: any error blocks the commit). Shown only in the wireframe | Decide before plan 2 | `docs/wireframes/web/importar-3-previsao.html` |
| TD-8 | Brand colour | Config `primary_color` is `#4a9b2f`; logo green is `#98c43b` (used in wireframes) | Club picks one | `clubs/triatlo-viseu.json` |
| TD-9 | Holidays / closures in the timetable | Coaches cancel sessions one by one (generation runs 14 days ahead, so Natal sessions appear around 10 December) | Club decides: "no-training period" feature, or keep per-session cancel | `training_slots`, `generate_sessions` |
| TD-10 | Timetable group assignment for TD-1 | Club letter gives birth years: Iniciação 1 = 2018–2020, Iniciação 2 = 2017 + rest of Iniciação. This suggests Iniciação 2 is narrower than 9–11 | Club confirms age ranges (with TD-1) | `group_age_rules` |
| TD-11 | Revocation window (zero trust) | Access tokens live 1 hour (`jwt_expiry` 3600); disabling a coach stops refresh, but a current token works until it expires | Shorten `jwt_expiry` to 900 s (15 min) in `config.jsonc` and on each project; check the app refreshes silently | `supabase/config.jsonc`, project Auth settings |
| TD-12 | Bulk export alert (zero trust) | Exports are logged in `audit_log` but nobody is told | Alert the admin (dashboard banner, no email) when one user exports more than N times a day or outside 07:00–23:00 Lisbon | `audit_log`, web dashboard (W2) |

## Closed

_None yet._
