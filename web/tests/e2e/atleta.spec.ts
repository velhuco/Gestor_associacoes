import { expect, test, type Browser, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn, type TestUser } from './fixtures';

// The athlete record (W4–W5). One admin signs in once; the tests share that page and run in order.
const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const tag = crypto.randomUUID().slice(0, 6);
const athleteIds: string[] = [];
const sessionIds: string[] = [];
let admin: TestUser;
let page: Page;
let groups: { id: string; name: string }[] = [];
let athleteId = '';

async function newAthlete(row: Record<string, unknown>): Promise<string> {
  const { data, error } = await svc.from('athletes').insert(row).select('id').single();
  if (error) throw error;
  athleteIds.push(data.id);
  return data.id as string;
}

async function auditCount(action: string, id: string): Promise<number> {
  const { count, error } = await svc.from('audit_log').select('id', { count: 'exact', head: true })
    .eq('action', action).eq('details->>athlete_id', id);
  if (error) throw error;
  return count ?? 0;
}

test.describe.configure({ mode: 'serial' });

test.beforeAll(async ({ browser }: { browser: Browser }) => {
  const { data } = await svc.from('groups').select('id, name').eq('active', true).order('sort_order');
  groups = data!;
  athleteId = await newAthlete({
    first_name: 'Marta', last_name: `Ficha${tag}`, date_of_birth: '2013-05-14', sex: 'F', group_id: groups[0].id,
    phone: '912000111', guardian_name: 'Rui Encarregado', emergency_phone: '913000222', ftp_licence: `L${tag}`,
    licence_expiry: '2027-12-31', medical_exam_expiry: '2026-11-30', image_consent: true, consent_by: 'guardian',
  });
  await svc.from('athlete_private').insert({ athlete_id: athleteId, nif: '123456789', address: 'Rua Exemplo, 1', postal_code: '3500-000' });
  await svc.from('athlete_medical').insert({ athlete_id: athleteId, medical_notes: `Asma ligeira ${tag}` });
  await svc.from('body_measurements').insert({ athlete_id: athleteId, date: '2026-12-01', weight_kg: 42, height_cm: 152, sitting_height_cm: 78.5 });
  await svc.from('race_results').insert({
    athlete_id: athleteId, date: '2026-12-06', event_name: `Prova ${tag}`, distance: 'Supersprint',
    overall_seconds: 1930, swim_seconds: 302, t1_seconds: 48, bike_seconds: 930, t2_seconds: 31, run_seconds: 619,
    position_overall: 7, position_category: 3,
  });
  const { data: t, error: te } = await svc.from('tests')
    .insert({ name: `50 m livres ${tag}`, segment: 'natacao', unit: 'time', better: 'lower' }).select('id').single();
  if (te) throw te;
  await svc.from('test_results').insert([
    { test_id: t.id, athlete_id: athleteId, date: '2026-11-13', value: 40.8 },
    { test_id: t.id, athlete_id: athleteId, date: '2026-11-20', value: 41.2 },
  ]);
  await svc.from('assessments').insert({ athlete_id: athleteId, date: '2026-11-21', segment: 'corrida', score: 4, comment: `Boa passada ${tag}` });
  const { data: ss, error: se } = await svc.from('sessions').insert([
    { group_id: groups[0].id, starts_at: '2026-12-10T18:00:00Z', segment: 'natacao' },
    { group_id: groups[0].id, starts_at: '2026-12-07T18:00:00Z', segment: 'corrida' },
    { group_id: groups[0].id, starts_at: '2026-12-03T18:00:00Z', segment: 'ciclismo' },
    { group_id: groups[0].id, starts_at: '2026-12-01T18:00:00Z', segment: 'natacao' },
  ]).select('id');
  if (se) throw se;
  sessionIds.push(...ss.map((s) => s.id as string));
  await svc.from('attendance').insert([
    { session_id: ss[0].id, athlete_id: athleteId, status: 'present' },
    { session_id: ss[1].id, athlete_id: athleteId, status: 'excused' },
    { session_id: ss[2].id, athlete_id: athleteId, status: 'race' },
    { session_id: ss[3].id, athlete_id: athleteId, status: 'absent' },
  ]);

  admin = await makeUser('admin');
  page = await browser.newPage();
  await page.goto(`/entrar?voltar=/atletas/${athleteId}`);
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: `Marta Ficha${tag}` })).toBeVisible();
});

test.afterAll(async () => {
  await page?.close();
  if (sessionIds.length) await svc.from('sessions').delete().in('id', sessionIds);
  if (athleteIds.length) await svc.from('athletes').delete().in('id', athleteIds);
  await svc.from('tests').delete().like('name', `%${tag}`);
  if (admin) await svc.auth.admin.deleteUser(admin.id);
});

test('personal data, attendance and biometrics tabs', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await expect(page.getByText('912000111')).toBeVisible();
  await expect(page.getByText('Rui Encarregado')).toBeVisible();
  await expect(page.getByText('Rua Exemplo, 1')).toBeVisible();
  await expect(page.getByText('31/12/2027')).toBeVisible();

  await page.getByRole('tab', { name: 'Assiduidade' }).click();
  await expect(page.getByTestId('attendance-summary')).toContainText('50% presente');
  await expect(page.getByTestId('attendance-summary')).toContainText('1 falta');
  await expect(page.getByTestId('attendance-summary')).toContainText('1 justificada');
  await expect(page.getByTestId('attendance-summary')).toContainText('1 prova');
  await expect(page.getByRole('row').filter({ hasText: '10/12/2026' })).toContainText('Natação');

  await page.getByRole('tab', { name: 'Dados biométricos' }).click();
  const row = page.getByRole('row').filter({ hasText: '01/12/2026' });
  await expect(row).toContainText('42,0');
  await expect(row).toContainText('152,0');
  await expect(row).toContainText('18,2');
});

test('edit and save: the new phone survives a reload', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await page.getByRole('link', { name: 'Editar' }).click();
  await page.getByLabel('Contacto principal').fill('919876543');
  await page.getByRole('button', { name: 'Guardar' }).click();
  await expect(page.getByText('Alterações guardadas.')).toBeVisible();
  await page.reload();
  await expect(page.getByText('919876543')).toBeVisible();
});

test('concurrent edit is refused', async () => {
  await page.goto(`/atletas/${athleteId}?tab=dados&editar=1`);
  await expect(page.getByLabel('Contacto principal')).toBeVisible();
  // Another admin saves meanwhile: the row trigger moves updated_at.
  const { error } = await svc.from('athletes').update({ notes: `outra pessoa ${tag}` }).eq('id', athleteId);
  if (error) throw error;
  await page.getByLabel('Contacto principal').fill('910000000');
  await page.getByRole('button', { name: 'Guardar' }).click();
  await expect(page.getByRole('alert').filter({ hasText: /\S/ })).toHaveText('Esta ficha foi alterada por outra pessoa. Recarregue.');
  const { data } = await svc.from('athletes').select('phone').eq('id', athleteId).single();
  expect(data!.phone).toBe('919876543');
});

test('medical notes are shown on demand and the read is logged', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await expect(page.getByText(`Asma ligeira ${tag}`)).toHaveCount(0);
  const before = await auditCount('medical_read', athleteId);
  await page.getByRole('button', { name: 'Ver notas médicas' }).click();
  await expect(page.getByText(`Asma ligeira ${tag}`)).toBeVisible();
  await expect.poll(() => auditCount('medical_read', athleteId)).toBe(before + 1);
});
