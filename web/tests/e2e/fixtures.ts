// Test-only helpers. The service-role key is read from the local stack's env and never reaches the web app.
import { createClient } from '@supabase/supabase-js';
import { authenticator } from 'otplib';
import type { Page } from '@playwright/test';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });

export type TestUser = { id: string; email: string; password: string };

export async function makeUser(role: 'admin' | 'coach'): Promise<TestUser> {
  const email = `${role}-${crypto.randomUUID().slice(0, 8)}@test.local`;
  const password = 'Teste-12345!';
  const { data, error } = await svc.auth.admin.createUser({
    email, password, email_confirm: true, app_metadata: { role }, user_metadata: { full_name: 'Utilizador Teste' },
  });
  if (error) throw error;
  return { id: data.user.id, email, password };
}

export async function signIn(page: Page, u: TestUser) {
  await page.getByLabel('Email').fill(u.email);
  await page.getByLabel('Palavra-passe').fill(u.password);
  await page.getByRole('button', { name: 'Entrar' }).click();
}

// A TOTP code is valid once per 30 s step; wait for a fresh step rather than reuse one.
let lastStep = 0;
export async function totpCode(secret: string): Promise<string> {
  let step = Math.floor(Date.now() / 30_000);
  if (step === lastStep) {
    await new Promise((r) => setTimeout(r, (step + 1) * 30_000 - Date.now() + 500));
    step = Math.floor(Date.now() / 30_000);
  }
  lastStep = step;
  return authenticator.generate(secret);
}

export async function enrolTotp(page: Page): Promise<string> {
  const secret = (await page.getByTestId('totp-secret').textContent())!.replace(/\s/g, '');
  await page.getByLabel('Código de 6 dígitos').fill(await totpCode(secret));
  await page.getByRole('button', { name: 'Confirmar' }).click();
  return secret;
}
