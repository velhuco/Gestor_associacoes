import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { addDays, isoWeekday, lisbonToUtc, weekdayShort } from '../../lib/slots';
import { enrolTotp, makeUser, signIn } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const tag = crypto.randomUUID().slice(0, 6);
const groupName = `Horário ${tag}`;
const today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Lisbon' }).format(new Date());
const day1 = addDays(today, 1); // the new slot's day (tomorrow)
const day2 = addDays(today, 2); // the pre-existing slot's day
let groupId = '';
let seededSlot = '';

test.beforeAll(async () => {
  const { data: g, error } = await svc.from('groups').insert({ name: groupName, sort_order: 900 }).select('id').single();
  if (error) throw error;
  groupId = g.id;
  const { data: s, error: e2 } = await svc.from('training_slots').insert({
    group_id: groupId, weekday: isoWeekday(day2), start_time: '19:20', duration_minutes: 50, segment: 'natacao', location: 'Piscina do Fontelo',
  }).select('id').single();
  if (e2) throw e2;
  seededSlot = s.id;
});

test.afterAll(async () => {
  await svc.from('sessions').delete().eq('group_id', groupId);
  await svc.from('training_slots').delete().eq('group_id', groupId);
  await svc.from('groups').delete().eq('id', groupId);
});

async function asAdmin(page: Page) {
  const admin = await makeUser('admin');
  await page.goto('/entrar?voltar=/horario');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Horário dos treinos' })).toBeVisible();
  await page.goto(`/horario?grupo=${groupId}`);
  await expect(page.getByRole('heading', { name: 'Horário dos treinos' })).toBeVisible();
}

async function generate(page: Page, from: string, to: string) {
  await page.getByLabel('Gerar desde').fill(from);
  await page.getByLabel('Gerar até').fill(to);
  const done = page.waitForResponse((r) => r.request().method() === 'POST' && r.url().includes('/horario'));
  await page.getByRole('button', { name: 'Gerar treinos' }).click();
  await done;
  await expect(page.getByText(/treinos? criados?\./)).toBeVisible();
}

test('grid by group and weekday; add a slot, generate, cancel, regenerate', async ({ page }) => {
  await asAdmin(page);
  const grid = page.getByRole('table', { name: 'Horário semanal' });
  await expect(grid.getByRole('columnheader')).toHaveText(['', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom']);
  const row = grid.getByRole('row').filter({ hasText: groupName });
  await expect(row.getByRole('cell')).toHaveCount(7);
  const seeded = row.getByRole('cell').nth(isoWeekday(day2) - 1).getByTestId('slot');
  await expect(seeded).toContainText('19:20–20:10');
  await expect(seeded).toHaveAttribute('data-segment', 'natacao');
  await expect(seeded).toHaveCSS('border-left-color', 'rgb(47, 123, 191)');

  // Add Corrida 19:15–20:15 on tomorrow's weekday.
  const form = page.locator('#slot');
  await expect(form.getByRole('heading', { name: `Novo treino semanal · ${groupName}` })).toBeVisible();
  await form.getByLabel('Dia').selectOption(String(isoWeekday(day1)));
  await form.getByLabel('Segmento').selectOption('corrida');
  await form.getByLabel('Início').fill('19:15');
  await form.getByLabel('Fim').fill('20:15');
  await form.getByLabel('Local').fill('Pista de Atletismo');
  await form.getByRole('button', { name: 'Guardar' }).click();
  await expect(form.getByText('Treino semanal guardado.')).toBeVisible();
  const added = row.getByRole('cell').nth(isoWeekday(day1) - 1).getByTestId('slot');
  await expect(added).toContainText('19:15–20:15');
  await expect(added).toHaveAttribute('data-segment', 'corrida');
  await expect(added).toHaveCSS('border-left-color', 'rgb(111, 154, 31)');

  // Generate tomorrow only: one session appears in the upcoming list.
  const upcoming = page.getByRole('table', { name: 'Próximos treinos' });
  const session = upcoming.getByRole('row').filter({ hasText: '19:15 Corrida' });
  await expect(session).toHaveCount(0);
  await generate(page, day1, day1);
  await expect(session).toHaveCount(1);
  await expect(session).toContainText(weekdayShort(lisbonToUtc(day1, '19:15')));

  // Cancel it with a reason.
  await session.getByRole('button', { name: 'Cancelar' }).click();
  await session.getByLabel('Motivo').fill('Pista fechada');
  await session.getByRole('button', { name: 'Confirmar' }).click();
  await expect(session.getByText('Cancelado', { exact: true })).toBeVisible();
  await expect(session).toContainText('Pista fechada');

  // Generating again does not recreate it.
  await generate(page, day1, day1);
  await expect(session).toHaveCount(1);
  await expect(session.getByText('Cancelado', { exact: true })).toBeVisible();
  const { data: rows } = await svc.from('sessions').select('cancelled, notes, starts_at, slot_id').eq('group_id', groupId).not('slot_id', 'is', null);
  expect(rows).toHaveLength(1);
  expect(rows![0]).toMatchObject({ cancelled: true, notes: 'Pista fechada' });
  expect(new Date(rows![0].starts_at).toISOString()).toBe(lisbonToUtc(day1, '19:15'));
});

test('end ≤ start is refused; edit and deactivate a slot; extra session', async ({ page }) => {
  await asAdmin(page);
  const form = page.locator('#slot');

  // A new slot crossing midnight is refused.
  await form.getByLabel('Início').fill('23:30');
  await form.getByLabel('Fim').fill('00:30');
  await form.getByRole('button', { name: 'Guardar' }).click();
  await expect(form.getByText('A hora de fim tem de ser depois do início')).toBeVisible();

  // Edit the pre-existing slot: the form opens with its values.
  const row = page.getByRole('table', { name: 'Horário semanal' }).getByRole('row').filter({ hasText: groupName });
  await row.getByTestId('slot').filter({ hasText: '19:20' }).click();
  await expect(form.getByRole('heading', { name: `Treino semanal · ${groupName}` })).toBeVisible();
  await expect(form.getByLabel('Início')).toHaveValue('19:20');
  await expect(form.getByLabel('Fim')).toHaveValue('20:10');
  await form.getByLabel('Fim').fill('19:20');
  await form.getByRole('button', { name: 'Guardar' }).click();
  await expect(form.getByText('A hora de fim tem de ser depois do início')).toBeVisible();

  // Generate its day, then change the end: the upcoming session follows the timetable.
  await generate(page, day2, day2);
  await form.getByLabel('Fim').fill('20:30');
  await form.getByRole('button', { name: 'Guardar' }).click();
  await expect(form.getByText('Treino semanal guardado.')).toBeVisible();
  await expect(row.getByTestId('slot').filter({ hasText: '19:20–20:30' })).toBeVisible();
  // Regenerated over the next 14 days with the new duration (day2 and the same weekday after it).
  const { data: s1 } = await svc.from('sessions').select('duration_minutes, slot_date').eq('slot_id', seededSlot);
  expect(s1!.map((x) => x.slot_date)).toContain(day2);
  expect(s1!.every((x) => x.duration_minutes === 70)).toBe(true);

  // Deactivate: struck through in the grid, its future session removed.
  await form.getByRole('button', { name: 'Desativar' }).click();
  await expect(form.getByRole('button', { name: 'Reativar' })).toBeVisible();
  await expect(row.getByTestId('slot').filter({ hasText: '19:20' })).toHaveAttribute('data-active', 'false');
  const { data: s2 } = await svc.from('sessions').select('id').eq('slot_id', seededSlot);
  expect(s2).toEqual([]);

  // Extra session outside the timetable.
  await page.getByRole('button', { name: '+ Treino extra (fora do horário)' }).click();
  const extra = page.locator('#extra');
  await extra.getByLabel('Data').fill(day1);
  await extra.getByLabel('Início').fill('07:00');
  await extra.getByLabel('Fim').fill('07:00');
  await extra.getByRole('button', { name: 'Criar treino extra' }).click();
  await expect(extra.getByText('A hora de fim tem de ser depois do início')).toBeVisible();
  await extra.getByLabel('Fim').fill('08:00');
  await extra.getByLabel('Segmento').selectOption('ciclismo');
  await extra.getByLabel('Local').fill('Fontelo');
  await extra.getByRole('button', { name: 'Criar treino extra' }).click();
  const extraRow = page.getByRole('table', { name: 'Próximos treinos' }).getByRole('row').filter({ hasText: '07:00 Ciclismo' });
  await expect(extraRow).toContainText('Extra');
  await expect(extraRow).toContainText('Fontelo');
  const { data: s3 } = await svc.from('sessions').select('starts_at, duration_minutes, slot_id').eq('group_id', groupId).is('slot_id', null);
  expect(s3).toHaveLength(1);
  expect(new Date(s3![0].starts_at).toISOString()).toBe(lisbonToUtc(day1, '07:00'));
  expect(s3![0].duration_minutes).toBe(60);
});
