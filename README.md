# Athlete Management App (Triatlo Viseu is the first club)

An athlete management system for sports clubs. Each club gets its own installation:

- an **Android app** for coaches (Flutter), unlocked with fingerprint or face;
- a **web admin panel** (Next.js on Vercel);
- a **Supabase backend** (Postgres with row-level security, Edge Functions) in the EU.

The first club is **Triatlo Viseu (Associação Os Infantes de Viseu)**.

## Documents

| Document | For |
|---|---|
| [Design (English)](docs/superpowers/specs/2026-12-10-ctviseu-athlete-app-design.md) | developer |
| [Design (Português)](docs/superpowers/specs/2026-12-10-ctviseu-athlete-app-design.pt.md) and [PDF](docs/club/Triatlo-Viseu-App-Gestao-Atletas-Design.pdf) | club |
| [Plan index](docs/superpowers/plans/2026-12-10-00-index.md) | developer |
| [Backend plan](docs/superpowers/plans/2026-12-10-01-backend.md) | developer |
| [Features and sprints](docs/superpowers/plans/2026-12-11-sprints.md) | developer |
| [Testing and security](docs/testing.md) | developer |
| [Changelog](CHANGELOG.md) | everyone |

## Repository layout

```
supabase/            backend: config, migrations, pgTAP tests, Edge Functions
docs/superpowers/    design (spec) and implementation plans
docs/club/           club-facing documents (PDF)
.github/workflows/   CI: database and function tests
```

## Running the backend locally

Needs Docker and Node 22.

```bash
npx supabase start          # local stack (Postgres, Auth, Storage, Functions)
npx supabase db reset       # apply migrations + seed
npx supabase test db        # run pgTAP tests
```

## Status

Phase 1 backend in progress; see the [changelog](CHANGELOG.md) for each sprint.
