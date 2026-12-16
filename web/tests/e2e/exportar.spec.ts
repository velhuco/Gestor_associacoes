import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import readXlsxFile from 'read-excel-file/node';
import os from 'node:os';
import path from 'node:path';
import { enrolTotp, makeUser, signIn } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const weekly = `weekly/e2e-${crypto.randomUUID().slice(0, 8)}.xlsx`;

test.beforeAll(async () => {
  const { error } = await svc.storage.from('exports')
    .upload(weekly, new Blob([new Uint8Array([80, 75, 3, 4])]), { contentType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' });
  if (error) throw error;
});
test.afterAll(async () => {
  await svc.storage.from('exports').remove([weekly]);
});

async function asAdmin(page: Page) {
  const admin = await makeUser('admin');
  await page.goto('/entrar?voltar=/exportar');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Exportar e cópias', level: 1 })).toBeVisible();
}

test('"Exportar tudo" downloads an .xlsx with the Atletas sheet; the template downloads too', async ({ page }) => {
  await asAdmin(page);
  const pending = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Exportar tudo' }).click();
  const dl = await pending;
  expect(dl.suggestedFilename()).toMatch(/\.xlsx$/);
  const file = path.join(os.tmpdir(), `e2e-${crypto.randomUUID()}.xlsx`);
  await dl.saveAs(file);
  const sheets = (await readXlsxFile(file)).map((s) => s.sheet);
  expect(sheets).toContain('Atletas');

  const pendingTpl = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Modelo de importação' }).click();
  expect((await pendingTpl).suggestedFilename()).toMatch(/template.*\.xlsx$/);
});

test('the weekly copies list a dump with a "Descarregar" link that downloads it', async ({ page }) => {
  await asAdmin(page);
  const name = weekly.slice('weekly/'.length);
  const row = page.getByRole('row').filter({ hasText: name });
  await expect(row).toBeVisible();
  const pending = page.waitForEvent('download');
  await row.getByRole('link', { name: 'Descarregar' }).click();
  expect((await pending).suggestedFilename()).toBe(name);
});
