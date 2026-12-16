import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const tag = crypto.randomUUID().slice(0, 6);
let groupId = '';

function isoDay(offset: number): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Lisbon' }).format(new Date(Date.now() + offset * 86_400_000));
}

test.beforeAll(async () => {
  const { data: groups } = await svc.from('groups').select('id').eq('active', true).order('sort_order');
  groupId = groups![1].id;
  const { error } = await svc.from('athletes').insert([
    { first_name: 'João', last_name: `Acentos${tag}`, group_id: groupId },
    { first_name: 'Zé', last_name: `Alerta${tag}`, group_id: groups![0].id, medical_exam_expiry: isoDay(10) },
    { first_name: 'Ana', last_name: `Valida${tag}`, group_id: groups![0].id, medical_exam_expiry: isoDay(200) },
  ]);
  if (error) throw error;
});

async function asAdmin(page: Page) {
  const admin = await makeUser('admin');
  await page.goto('/entrar?voltar=/atletas');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Atletas' })).toBeVisible();
}

test('search ignores accents and the filters combine', async ({ page }) => {
  await asAdmin(page);
  const search = page.getByLabel('Pesquisar');
  await search.fill(`joao acentos${tag}`);
  await search.press('Enter');
  await expect(page.getByRole('link', { name: `João Acentos${tag}` })).toBeVisible();
  await expect(page.getByRole('row')).toHaveCount(2); // header + one athlete

  // "Só com alertas" shows only athletes in v_expiry_alerts.
  await search.fill(tag);
  await page.getByLabel('Só com alertas').check();
  await page.getByRole('button', { name: 'Filtrar' }).click();
  await expect(page.getByRole('link', { name: `Zé Alerta${tag}` })).toBeVisible();
  await expect(page.getByText(`Ana Valida${tag}`)).toHaveCount(0);
  await expect(page.getByText(`João Acentos${tag}`)).toHaveCount(0);
});

test('the dashboard group card opens the list filtered by that group', async ({ page }) => {
  await asAdmin(page);
  await page.goto(`/atletas?grupo=${groupId}&q=${tag}`);
  await expect(page.getByRole('link', { name: `João Acentos${tag}` })).toBeVisible();
  await expect(page.getByText(`Zé Alerta${tag}`)).toHaveCount(0);
  await expect(page.getByLabel('Grupo')).toHaveValue(groupId);
});
