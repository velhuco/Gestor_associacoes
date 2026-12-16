import { defineConfig } from '@playwright/test';

// Runs against the local Supabase stack: `eval "$(npx supabase status -o env)"` first (see docs/runbook/web.md).
// E2E_PORT lets several checkouts run their suites side by side (default 3000).
const port = Number(process.env.E2E_PORT ?? 3000);
const env = {
  NEXT_PUBLIC_SUPABASE_URL: process.env.API_URL ?? '',
  NEXT_PUBLIC_SUPABASE_ANON_KEY: process.env.ANON_KEY ?? '',
};

export default defineConfig({
  testDir: 'tests/e2e',
  timeout: 60_000,
  workers: 1,
  use: { baseURL: `http://127.0.0.1:${port}`, locale: 'pt-PT', timezoneId: 'Europe/Lisbon' },
  webServer: {
    command: `pnpm build && pnpm start -p ${port}`,
    url: `http://127.0.0.1:${port}/entrar`,
    reuseExistingServer: !process.env.CI,
    timeout: 240_000,
    env,
  },
});
