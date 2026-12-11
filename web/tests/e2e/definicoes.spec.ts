import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { setupCode } from '../../lib/setup-code';
import { enrolTotp, makeUser, signIn } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });

async function asAdmin(page: Page) {
  const admin = await makeUser('admin');
  await page.goto('/entrar?voltar=/definicoes');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Definições do clube', level: 1 })).toBeVisible();
}

test('the app setup code is setupCode(url, publishable key, club name) and its QR renders', async ({ page }) => {
  const { data: club } = await svc.from('club_settings').select('club_name').single();
  await asAdmin(page);
  const expected = setupCode(process.env.API_URL!, process.env.ANON_KEY!, club!.club_name);
  await expect(page.getByTestId('setup-code')).toHaveText(expected);
  const qr = page.getByRole('img', { name: 'Código QR de configuração da app' });
  await expect(qr).toBeVisible();
  expect((await qr.boundingBox())!.width).toBeGreaterThan(100);
});

test('settings save group_mode (club-wide)', async ({ page }) => {
  test.skip(!process.env.E2E_CLUB_WIDE, 'changes club-wide settings; run alone');
  const { data: before } = await svc.from('club_settings').select('*').single();
  const other = before!.group_mode === 'open' ? 'by_group' : 'open';
  try {
    await asAdmin(page);
    await page.getByLabel(other === 'open' ? /Aberto/ : /Por grupo/).check();
    await page.getByLabel('Confirmo a mudança do modo de grupos').check();
    await page.getByRole('button', { name: 'Guardar definições' }).click();
    await expect(page.getByText('Definições guardadas.')).toBeVisible();
    const { data: after } = await svc.from('club_settings').select('group_mode').single();
    expect(after!.group_mode).toBe(other);
    await page.reload();
    await expect(page.getByLabel(other === 'open' ? /Aberto/ : /Por grupo/)).toBeChecked();
  } finally {
    const { id: _id, ...rest } = before!;
    await svc.from('club_settings').update(rest).eq('id', true);
  }
});
