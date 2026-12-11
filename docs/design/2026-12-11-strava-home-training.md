# Design note: Formação Avançada home training from Strava

Status: **proposal, not approved, nothing built.** Sprint S15, 2026-12-11.

## The need

Formação Avançada athletes train at home between club sessions (runs, rides). The coaches want to see that work next to club
attendance and tests, without retyping it.

## What Strava allows (checked 2026-12-11)

- Since November 2024 Strava's API Agreement lets a third-party app **show a user's Strava data only to that user**. Strava
  says coaching platforms "focused on providing feedback to users" remain allowed, but commentators read the terms as
  **barring display to a coach**, and apps differ. A coach seeing an athlete's activities is exactly our use case, so it is
  in the grey zone.
- Data from the API may not be used in AI models.
- A newer agreement reported for **1 June 2026** adds a **paid subscription requirement for most developers** (secondary
  source, to verify on Strava's developer site). If true, it breaks the €0/month budget.
- Webhooks exist (one subscription per app); rate limits apply per app (15-minute and daily caps), which is fine for one club.

**Conclusion:** we should not build on the Strava API until Strava confirms in writing that a club coach may see the
activities of athletes who authorised the app, and what it costs.

## Options

| | Option | Cost | Risk | Effort |
|---|---|---|---|---|
| A | **Private Strava club** "Triatlo Viseu Formação Avançada": athletes join, coaches follow it in Strava itself. Our app only records "Treino em casa: sim/não" per week if wanted. | €0 | None (no API) | ~0 |
| B | **Manual entry in our app**: the coach (or, in phase 3, the athlete) logs a home session: date, segment, minutes, distance, RPE. | €0 | None | 1 sprint |
| C | **Strava API integration**: athlete authorises once (OAuth); Strava webhook → Edge Function `strava-webhook` → table `external_activities` (summary only: date, sport, duration, distance, avg HR); shown on the athlete's Assiduidade tab and weekly report. Deauthorisation webhook deletes the athlete's rows. | Possibly paid | Strava terms; minors' consent | 3–4 sprints |

**Recommendation:** start with **A** now (no build), add **B** if the coaches want it in their reports, and keep **C** for
after Strava confirms the coach use case and price.

## If C goes ahead: what it needs

- Athletes or guardians authorise in a browser page we host (the app has no athlete accounts in phase 1).
- **Guardian consent** for under-18s, recorded like the other consents, naming Strava as the source and saying who sees the data.
  Check Strava's own minimum age for its users in Portugal.
- Store **summaries only**, no GPS tracks (home locations of minors).
- Tokens stored server-side in Vault, never in the app.
- New tests: webhook signature/verify-token check, deauthorise deletes rows, RLS on `external_activities` like `attendance`.

## Questions

1. Which athletes: only Formação Avançada? Do they all use Strava (some may use Garmin Connect or nothing)?
2. Is option A (a private Strava club) enough for the coaches?
3. Should the club ask Strava (developers@strava.com) about the coach use case before we spend sprints on it?

Sources: Strava press release on the API agreement update (press.strava.com/articles/updates-to-stravas-api-agreement);
DC Rainmaker, Nov 2024 (dcrainmaker.com/2024/11/stravas-changes-to-kill-off-apps.html); Sensai, 2026
(sensai.fit/blog/what-syncs-with-strava-2026), unverified.
