# Runbook: web admin panel

The panel lives in `web/` (Next.js 16, App Router). It holds **no service-role key**: only the project URL and the
publishable key, and every read and write runs under the signed-in admin's session and the database's RLS.

## Local development

```bash
npx supabase start -x studio,imgproxy,logflare,vector,supavisor,mailpit   # from the repo root
cd web && pnpm install
eval "$(npx supabase status -o env)"
NEXT_PUBLIC_SUPABASE_URL=$API_URL NEXT_PUBLIC_SUPABASE_ANON_KEY=$ANON_KEY pnpm dev
```

Tests: `pnpm lint` (typecheck), `pnpm test` (Vitest), and end-to-end with the env exported as above plus
`export API_URL ANON_KEY SERVICE_ROLE_KEY && pnpm exec playwright test --trace off`. The e2e helpers create their own
users with the local service-role key; it never reaches the app.

## Sign-in

1. Email + password (accounts are created by an admin; signups are off; no email is sent).
2. First time: enrol an authenticator app from the QR code (or the text code). Later: the 6-digit code.
3. Coaches can use the panel too, with the same 2-step code. They see only **Atletas** and **Horário dos treinos**;
   the admin pages (Painel, Treinadores e grupos, Importar, Exportar e cópias, Registo de alterações, Mudanças de grupo,
   Definições do clube, Novo atleta) send them back to Atletas. In the athlete record they don't get Anonimizar,
   Mudar de grupo or the Histórico tab. Every opening of medical notes is logged, admin or coach. A deactivated
   account sees "Sem acesso".
4. An expired session returns to the page the admin was on after signing in again.

## Deploy to Vercel (done by the owner of the Vercel account)

1. Vercel → Add New → Project → import `velhuco/Gestor_associacoes`, **Root Directory `web`**. `web/vercel.json`
   sets the Frankfurt region (`fra1`), pnpm and the build command.
2. Environment variables (Production and Preview): `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY`
   of the staging project (`https://kmbeiblxrlvuedkepndz.supabase.co`, publishable key from the Supabase dashboard,
   Settings → API Keys). Never add a service-role key.
3. Supabase → Authentication → URL Configuration: set Site URL to the Vercel URL.
4. Every pull request gets a preview deployment; `main` deploys to production.

## Security headers

`next.config.ts` sets a Content-Security-Policy (`connect-src` limited to the Supabase URL, `frame-ancestors 'none'`),
`nosniff`, `Referrer-Policy: same-origin` and a Permissions-Policy. CI runs `pnpm audit --prod --audit-level high`.
