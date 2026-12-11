import { expect, test } from '@playwright/test';
import { enrolTotp, makeUser, signIn, totpCode } from './fixtures';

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

test('coach is refused', async ({ page }) => {
  const u = await makeUser('coach');
  await page.goto('/entrar');
  await signIn(page, u);
  await expect(page).toHaveURL(/\/sem-acesso$/);
  await expect(page.getByText('Este painel é só para administradores')).toBeVisible();
});

test('expired session returns to the page', async ({ page, context }) => {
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
