import { expect, test } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const tag = `e2e${crypto.randomUUID().slice(0, 8)}`;
// Back-dated entries so the date filter isolates them from what other tests log today.
const day = `2001-0${1 + Math.floor(Math.random() * 9)}-1${Math.floor(Math.random() * 9)}`;
const ids: number[] = [];

test.beforeAll(async () => {
  const { data, error } = await svc.from('audit_log').insert([
    { action: 'export', at: `${day}T10:00:00Z`, details: { scope: 'all', nota: `exp-${tag}` } },
    { action: 'import', at: `${day}T11:00:00Z`, details: { kind: 'athletes', nota: `imp-${tag}` } },
    { action: 'export', at: '2000-06-15T10:00:00Z', details: { scope: 'all', nota: `old-${tag}` } },
  ]).select('id');
  if (error) throw error;
  ids.push(...data.map((r) => r.id as number));
});
test.afterAll(async () => {
  await svc.from('audit_log').delete().in('id', ids);
});

test('the change log filters by action and date', async ({ page }) => {
  const admin = await makeUser('admin');
  await page.goto('/entrar?voltar=/registo');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Registo de alterações', level: 1 })).toBeVisible();

  await page.locator('input[name=de]').fill(day);
  await page.locator('input[name=ate]').fill(day);
  await page.getByRole('button', { name: 'Filtrar' }).click();
  await expect(page.getByText(`exp-${tag}`)).toBeVisible();
  await expect(page.getByText(`imp-${tag}`)).toBeVisible();
  await expect(page.getByText(`old-${tag}`)).toHaveCount(0);

  await page.getByLabel('Ação').selectOption('export');
  await page.getByRole('button', { name: 'Filtrar' }).click();
  await expect(page).toHaveURL(/acao=export/);
  const row = page.getByRole('row').filter({ hasText: `exp-${tag}` });
  await expect(row).toBeVisible();
  await expect(row.getByText('Exportação')).toBeVisible();
  const [y, m, d] = day.split('-');
  await expect(row.getByText(`${d}/${m}/${y}`)).toBeVisible();
  await expect(page.getByText(`imp-${tag}`)).toHaveCount(0);

  await page.locator('input[name=de]').fill('2000-06-01');
  await page.locator('input[name=ate]').fill('2000-06-30');
  await page.getByRole('button', { name: 'Filtrar' }).click();
  await expect(page.getByText(`old-${tag}`)).toBeVisible();
  await expect(page.getByText(`exp-${tag}`)).toHaveCount(0);
});
