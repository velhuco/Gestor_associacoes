import { expect, test } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn, totpCode } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });

test('admin without TOTP is sent to enrolment', async ({ page }) => {
  const u = await makeUser('admin');
  await page.goto('/entrar');
  await signIn(page, u);
  await expect(page).toHaveURL(/\/entrar\/totp/);
  await expect(page.getByRole('img', { name: 'Código QR' })).toBeVisible();
  await expect(page.getByLabel('Código de 6 dígitos')).toBeVisible();
});

test('admin with TOTP reaches the dashboard', async ({ page }) => {
  const u = await makeUser('admin');
  await page.goto('/entrar');
  await signIn(page, u);
  await enrolTotp(page);
  await expect(page).toHaveURL(/\/painel$/);
  await expect(page.getByRole('heading', { name: 'Painel', level: 1 })).toBeVisible();
});

test('wrong code', async ({ page }) => {
  const u = await makeUser('admin');
  await page.goto('/entrar');
  await signIn(page, u);
  await expect(page.getByTestId('totp-secret')).toBeVisible();
  await page.getByLabel('Código de 6 dígitos').fill('000000');
  await page.getByRole('button', { name: 'Confirmar' }).click();
  await expect(page.getByText('Código inválido')).toBeVisible();
  await expect(page).toHaveURL(/\/entrar\/totp/);
});

test('a coach also needs the 2-step code', async ({ page }) => {
  const u = await makeUser('coach');
  await page.goto('/entrar');
  await signIn(page, u);
  await expect(page).toHaveURL(/\/entrar\/totp/);
});

test('a deactivated coach is refused', async ({ page }) => {
  const u = await makeUser('coach');
  await svc.from('profiles').update({ active: false }).eq('id', u.id);
  await page.goto('/entrar');
  await signIn(page, u);
  await enrolTotp(page);
  await expect(page).toHaveURL(/\/sem-acesso$/);
  await expect(page.getByText('A sua conta não tem acesso ao painel')).toBeVisible();
});

test('expired session returns to the page', async ({ page, context }) => {
  test.setTimeout(90_000); // two TOTP codes in different 30 s steps, possibly after another test used one
  const u = await makeUser('admin');
  await page.goto('/entrar');
  await signIn(page, u);
  const secret = await enrolTotp(page);
  await expect(page).toHaveURL(/\/painel$/);
  await context.clearCookies();
  await page.goto('/atletas?alertas=1');
  await expect(page).toHaveURL(/\/entrar\?voltar=%2Fatletas%3Falertas%3D1$/);
  await signIn(page, u);
  await expect(page).toHaveURL(/\/entrar\/totp/);
  await page.getByLabel('Código de 6 dígitos').fill(await totpCode(secret));
  await page.getByRole('button', { name: 'Confirmar' }).click();
  await expect(page).toHaveURL(/\/atletas\?alertas=1$/);
});
