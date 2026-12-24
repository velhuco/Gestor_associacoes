import { expect, test, type Browser, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn, type TestUser } from './fixtures';

// A coach in the web panel: 2-step code, only the athletes and the schedule, no admin pages,
// medical notes behind "Ver notas médicas" with every read logged.
const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const tag = crypto.randomUUID().slice(0, 6);
let coach: TestUser;
let page: Page;
let athleteId = '';
let previousMode = 'open';

test.describe.configure({ mode: 'serial' });

test.beforeAll(async ({ browser }: { browser: Browser }) => {
  const { data: club } = await svc.from('club_settings').select('id, group_mode').single();
  previousMode = club!.group_mode;
  await svc.from('club_settings').update({ group_mode: 'open' }).eq('id', club!.id);
  const { data: g } = await svc.from('groups').select('id').eq('active', true).order('sort_order').limit(1);
  const { data: a, error } = await svc.from('athletes').insert({
    first_name: 'Rita', last_name: `Treino${tag}`, date_of_birth: '2014-02-02', sex: 'F', group_id: g![0].id,
  }).select('id').single();
  if (error) throw error;
  athleteId = a.id;
  await svc.from('athlete_medical').insert({ athlete_id: athleteId, medical_notes: `Alergia ${tag}` });
  coach = await makeUser('coach');
  page = await browser.newPage();
  await page.goto('/entrar');
  await signIn(page, coach);
  await expect(page).toHaveURL(/\/entrar\/totp/);
  await enrolTotp(page);
});

test.afterAll(async () => {
  await svc.from('athletes').delete().eq('id', athleteId);
  const { data: club } = await svc.from('club_settings').select('id').single();
  await svc.from('club_settings').update({ group_mode: previousMode }).eq('id', club!.id);
  await page.close();
});

test('a coach lands on the athletes and sees only their menu', async () => {
  await expect(page).toHaveURL(/\/atletas$/);
  const nav = page.getByRole('navigation', { name: 'Menu principal' });
  await expect(nav.getByRole('link', { name: 'Atletas' })).toBeVisible();
  await expect(nav.getByRole('link', { name: 'Horário dos treinos' })).toBeVisible();
  for (const n of ['Painel', 'Treinadores e grupos', 'Importar', 'Exportar e cópias', 'Registo de alterações', 'Mudanças de grupo', 'Definições do clube']) {
    await expect(nav.getByRole('link', { name: n })).toHaveCount(0);
  }
  await expect(page.getByRole('link', { name: '+ Novo atleta' })).toHaveCount(0);
  await expect(page.getByRole('checkbox', { name: /Selecionar/ })).toHaveCount(0);
});

test('admin pages send a coach back to the athletes', async () => {
  for (const p of ['/painel', '/treinadores', '/importar', '/exportar', '/registo', '/mudancas-grupo', '/definicoes', '/atletas/novo']) {
    await page.goto(p);
    await expect(page, p).toHaveURL(/\/atletas$/);
  }
  const r = await page.request.post('/exportar/ficheiro', { data: { scope: 'all' } });
  expect(r.url()).toMatch(/\/atletas$/);
  expect(r.headers()['content-type']).toContain('text/html');
});

test('the athlete record: no admin actions, medical notes on demand and logged', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await expect(page.getByRole('heading', { name: `Rita Treino${tag}` })).toBeVisible();
  await expect(page.getByRole('button', { name: /Anonimizar/ })).toHaveCount(0);
  await expect(page.getByRole('button', { name: /Mudar de grupo|Pôr num grupo/ })).toHaveCount(0);
  await expect(page.getByRole('tab', { name: 'Histórico' })).toHaveCount(0);
  await expect(page.getByText(`Alergia ${tag}`)).toHaveCount(0);
  await page.getByRole('button', { name: 'Ver notas médicas' }).click();
  await expect(page.getByText(`Alergia ${tag}`)).toBeVisible();
  const { count } = await svc.from('audit_log').select('id', { count: 'exact', head: true })
    .eq('action', 'medical_read').eq('actor', coach.id).eq('details->>athlete_id', athleteId);
  expect(count).toBe(1);
});

test('a coach adds and corrects a measurement', async () => {
  await page.goto(`/atletas/${athleteId}?tab=biometricos`);
  await page.getByRole('button', { name: '+ Nova medição' }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByLabel('Data').fill('2026-12-01');
  await dialog.getByLabel('Peso (kg)').fill('38,5');
  await dialog.getByLabel('Altura (cm)').fill('145');
  await dialog.getByLabel('Altura sentado 90º (cm)').fill('75');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  const row = page.getByRole('row').filter({ hasText: '01/12/2026' });
  await expect(row).toContainText('38,5');
  await row.getByRole('button', { name: 'Corrigir' }).click();
  await page.getByRole('dialog').getByLabel('Peso (kg)').fill('39');
  await page.getByRole('dialog').getByRole('button', { name: 'Guardar' }).click();
  await expect(page.getByRole('row').filter({ hasText: '01/12/2026' })).toContainText('39,0');
});

test('a coach records a race and an assessment', async () => {
  await page.goto(`/atletas/${athleteId}?tab=cronometragem`);
  await page.getByRole('button', { name: '+ Novo resultado' }).click();
  let dialog = page.getByRole('dialog');
  await dialog.getByLabel('Prova').fill(`Duatlo ${tag}`);
  await dialog.getByLabel('Data').fill('2026-12-06');
  await dialog.getByLabel('Tempo final').fill('31:05');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  await expect(page.getByRole('row').filter({ hasText: `Duatlo ${tag}` })).toContainText('31:05');

  await page.goto(`/atletas/${athleteId}?tab=testes`);
  await page.getByRole('button', { name: '+ Nova avaliação' }).click();
  dialog = page.getByRole('dialog');
  await dialog.getByLabel('Segmento').selectOption({ label: 'Corrida' });
  await dialog.getByLabel('Avaliação (1 a 5)').selectOption('4');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  await expect(page.getByRole('row').filter({ hasText: 'Corrida' })).toContainText('4/5');
});
