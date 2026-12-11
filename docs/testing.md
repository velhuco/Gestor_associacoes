# Testing and security strategy

Every change runs these in CI (`.github/workflows/`). A sprint is done only when they pass.

## Functional tests

| Layer | Unit tests | Integration tests | Framework |
|---|---|---|---|
| Database (schema, RLS, SQL functions) | each function and policy | access rules per role, in both group modes; import, season change | **pgTAP** via `supabase test db` |
| Edge Functions | workbook builder, validation | real calls against the local stack (auth, RLS, storage) | **Deno test** |
| Web panel | components, form validation | end-to-end in a browser: login + TOTP, import, export | **Vitest**, **Playwright** |
| Android app | models, validation | widget tests; on-device flows incl. biometric lock (mocked in CI) | **flutter_test**, **integration_test** |
| Real devices / users | — | 2 Android phones (fingerprint + face); one week of club acceptance testing | manual checklist |

Tests are written first (red), then the code (green), then committed.

## Security testing

The commercial Black Duck tool covers dependency vulnerabilities, open-source licence compliance and code scanning. We cover the same ground with free, widely used tools:

| Risk | Tool | When |
|---|---|---|
| Vulnerable dependencies (npm, Deno, Dart/pub) | **OSV-Scanner** (Google; OSV + GitHub advisories) | every push + weekly |
| Licences unsuitable for software we sell (GPL/AGPL etc.) | **OSV-Scanner licence check** (allow-list of permissive licences) | every push |
| Bugs and insecure patterns in our code (TypeScript, Dart) | **Semgrep** (SAST) | every push |
| Secrets committed by mistake (keys, passwords, keystores) | **gitleaks** | every push, full history |
| Database security (RLS off, unsafe functions, exposed views) | **Supabase `db lint`** in CI + **Supabase security advisors** on staging/production | every push / every deploy |
| Access-control bugs (the biggest risk: children's data) | **pgTAP tests** for every role and table, in both group modes | every push |
| Dependency updates | **Dependabot** (GitHub) | weekly |

Before go-live: a manual review of the app (OWASP MASVS checklist, the mobile security standard) and of the web panel (OWASP ASVS level 1).
If a client ever requires a Black Duck report specifically, the same repository can be scanned with it without changes.
