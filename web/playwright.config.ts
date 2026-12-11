import { defineConfig } from '@playwright/test';

// Runs against the local Supabase stack: `eval "$(npx supabase status -o env)"` first (see docs/runbook/web.md).
const env = {
  NEXT_PUBLIC_SUPABASE_URL: process.env.API_URL ?? '',
  NEXT_PUBLIC_SUPABASE_ANON_KEY: process.env.ANON_KEY ?? '',
};

export default defineConfig({
  testDir: 'tests/e2e',
  timeout: 60_000,
  workers: 1,
  use: { baseURL: 'http://127.0.0.1:3000', locale: 'pt-PT', timezoneId: 'Europe/Lisbon' },
  webServer: {
    command: 'pnpm build && pnpm start',
    url: 'http://127.0.0.1:3000/entrar',
    reuseExistingServer: !process.env.CI,
    timeout: 240_000,
    env,
  },
});
