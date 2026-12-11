import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn, type TestUser } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const tag = crypto.randomUUID().slice(0, 8);
const groupA = `W7 A ${tag}`;
const groupB = `W7 B ${tag}`;
const coachName = `Treinador ${tag}`;
const coachEmail = `treinador-${tag}@test.local`;
// Seeded "Iniciação 1" owns ages 6–8 and age ranges may not overlap, so this test uses its own band.
const base = 40 + Math.floor(Math.random() * 50);
const groupIds: string[] = [];
const userIds: string[] = [];

test.beforeAll(async () => {
  const { data, error } = await svc.from('groups')
    .insert([{ name: groupA, sort_order: 900 }, { name: groupB, sort_order: 901 }]).select('id, name');
  if (error) throw error;
  groupIds.push(data.find((g) => g.name === groupA)!.id, data.find((g) => g.name === groupB)!.id);
  const { error: re } = await svc.from('group_age_rules').insert({ group_id: groupIds[1], ages: `[${base},${base + 3})` });
  if (re) throw re;
});

test.afterAll(async () => {
  const { data } = await svc.from('profiles').select('id').eq('email', coachEmail);
  for (const id of [...userIds, ...(data ?? []).map((p) => p.id)]) await svc.auth.admin.deleteUser(id);
  if (groupIds.length) await svc.from('groups').delete().in('id', groupIds);
  await svc.from('groups').delete().like('name', `W7 % ${tag}`);
});

async function asAdmin(page: Page): Promise<TestUser> {
  const admin = await makeUser('admin');
  userIds.push(admin.id);
  await page.goto('/entrar?voltar=/treinadores');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Treinadores e grupos' })).toBeVisible();
  return admin;
}

async function canSignIn(email: string, password: string): Promise<boolean> {
  const anon = createClient(process.env.API_URL!, process.env.ANON_KEY!, { auth: { persistSession: false } });
  const { error } = await anon.auth.signInWithPassword({ email, password });
  return !error;
}

async function readPassword(page: Page, title: string): Promise<string> {
  const dialog = page.getByRole('dialog', { name: title });
  await expect(dialog).toBeVisible();
  const pw = (await dialog.getByTestId('temp-password').textContent())!.trim();
  expect(pw).toMatch(/^[A-HJ-NP-Za-km-z2-9]{12}$/);
  await expect(dialog.getByText('nenhum email é enviado')).toBeVisible();
  await dialog.getByRole('button', { name: 'Copiar' }).click();
  await expect(dialog.getByRole('button', { name: 'Copiado' })).toBeVisible();
  expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(pw);
  await dialog.getByRole('button', { name: 'Fechar' }).click();
  await expect(dialog).toHaveCount(0);
  return pw;
}

test('coach accounts: create with a one-time password, change groups, reset, disable', async ({ page, context }) => {
  await context.grantPermissions(['clipboard-read', 'clipboard-write']);
  await asAdmin(page);

  // Create: the temporary password is shown once, with "Copiar".
  await page.getByRole('button', { name: '+ Novo treinador' }).click();
  const form = page.getByRole('form', { name: 'Novo treinador' });
  await form.getByLabel('Nome').fill(coachName);
  await form.getByLabel('Email (para entrar)').fill(coachEmail);
  await form.getByLabel(groupA).check();
  await form.getByLabel('Papel').selectOption('coach');
  await form.getByRole('button', { name: 'Criar conta' }).click();
  const first = await readPassword(page, 'Conta criada');

  const row = page.getByRole('table', { name: 'Treinadores' }).getByRole('row').filter({ hasText: coachName });
  await expect(row.getByText('Muda palavra-passe', { exact: true })).toBeVisible();
  await expect(row.getByText(groupA)).toBeVisible();
  await page.reload();
  await expect(page.getByText(first)).toHaveCount(0); // shown only once
  const { data: prof } = await svc.from('profiles').select('id, must_change_password, role, active').eq('email', coachEmail).single();
  expect(prof).toMatchObject({ must_change_password: true, role: 'coach', active: true });
  userIds.push(prof!.id);
  expect(await canSignIn(coachEmail, first)).toBe(true);

  // Change the coach's groups: A → B.
  await row.getByRole('button', { name: 'Editar' }).click();
  const edit = page.getByRole('dialog', { name: `Editar ${coachName}` });
  await edit.getByLabel(groupA).uncheck();
  await edit.getByLabel(groupB).check();
  await edit.getByRole('button', { name: 'Guardar grupos' }).click();
  await expect(edit.getByText('Grupos guardados.')).toBeVisible();
  await expect(row.getByText(groupB)).toBeVisible();
  await expect(row.getByText(groupA)).toHaveCount(0);
  const { data: cg } = await svc.from('coach_groups').select('group_id').eq('coach_id', prof!.id);
  expect(cg!.map((r) => r.group_id)).toEqual([groupIds[1]]);

  // Reset the password: a new one, shown once; the old one stops working.
  await edit.getByRole('button', { name: 'Repor palavra-passe' }).click();
  const second = await readPassword(page, 'Nova palavra-passe');
  expect(second).not.toBe(first);
  expect(await canSignIn(coachEmail, second)).toBe(true);
  expect(await canSignIn(coachEmail, first)).toBe(false);

  // Disable: chip "Desativado", and the account can no longer sign in.
  await row.getByRole('button', { name: 'Editar' }).click();
  await edit.getByRole('button', { name: 'Desativar' }).click();
  await expect(row.getByText('Desativado', { exact: true })).toBeVisible();
  const { data: off } = await svc.from('profiles').select('active').eq('id', prof!.id).single();
  expect(off!.active).toBe(false);
  expect(await canSignIn(coachEmail, second)).toBe(false);

  // Enable again.
  await edit.getByRole('button', { name: 'Reativar' }).click();
  await expect(row.getByText('Muda palavra-passe', { exact: true })).toBeVisible();
});

test('group ages: overlapping ranges are refused, a free range is saved to group_age_rules', async ({ page }) => {
  await asAdmin(page);
  const groups = page.getByRole('table', { name: 'Grupos' });
  const row = () => groups.getByRole('row').filter({ hasText: groupA });
  await expect(groups.getByRole('row').filter({ hasText: groupB }).getByText(`${base}–${base + 2}`)).toBeVisible();

  // 6–8 belongs to the seeded "Iniciação 1": refused with an explanation.
  await row().getByRole('button', { name: 'Editar' }).click();
  await row().getByLabel('Idade mínima').fill('6');
  await row().getByLabel('Idade máxima').fill('8');
  await row().getByRole('button', { name: 'Guardar' }).click();
  await expect(row().getByRole('alert')).toHaveText('Estas idades sobrepõem-se às de outro grupo.');

  await row().getByLabel('Idade mínima').fill(String(base + 3));
  await row().getByLabel('Idade máxima').fill(String(base + 5));
  await row().getByRole('button', { name: 'Guardar' }).click();
  await expect(row().getByText(`${base + 3}–${base + 5}`)).toBeVisible();
  const { data } = await svc.from('group_age_rules').select('ages').eq('group_id', groupIds[0]).single();
  expect(data!.ages).toBe(`[${base + 3},${base + 6})`);

  // Clearing both ages removes the rule.
  await row().getByRole('button', { name: 'Editar' }).click();
  await row().getByLabel('Idade mínima').fill('');
  await row().getByLabel('Idade máxima').fill('');
  await row().getByRole('button', { name: 'Guardar' }).click();
  await expect(row().getByRole('button', { name: 'Editar' })).toBeVisible();
  const { data: gone } = await svc.from('group_age_rules').select('ages').eq('group_id', groupIds[0]);
  expect(gone).toEqual([]);
});

test('a new group can be created from the page', async ({ page }) => {
  await asAdmin(page);
  const name = `W7 C ${tag}`;
  await page.getByRole('button', { name: '+ Novo grupo' }).click();
  await page.getByLabel('Nome do grupo').fill(name);
  await page.getByRole('button', { name: 'Criar grupo' }).click();
  await expect(page.getByRole('table', { name: 'Grupos' }).getByRole('row').filter({ hasText: name })).toBeVisible();
  const { data } = await svc.from('groups').select('id').eq('name', name).single();
  groupIds.push(data!.id);
});
