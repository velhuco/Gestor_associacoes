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

test('a measurement can be added in the panel, with the same checks as the app', async () => {
  await page.goto(`/atletas/${athleteId}?tab=biometricos`);
  await page.getByRole('button', { name: '+ Nova medição' }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByLabel('Data').fill('2026-12-05');
  await dialog.getByLabel('Altura (cm)').fill('110');
  await dialog.getByLabel('Altura sentado 90º (cm)').fill('120');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog.getByText('Tem de ser menor que a altura')).toBeVisible();

  await dialog.getByLabel('Peso (kg)').fill('43,5');
  await dialog.getByLabel('Altura (cm)').fill('153');
  await dialog.getByLabel('Altura sentado 90º (cm)').fill('79');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  const row = page.getByRole('row').filter({ hasText: '05/12/2026' });
  await expect(row).toContainText('43,5');
  await expect(row).toContainText('153,0');
  await expect(row).toContainText('74,0'); // leg = height - sitting height
  const { data } = await svc.from('body_measurements').select('weight_kg, height_cm, sitting_height_cm').eq('athlete_id', athleteId).eq('date', '2026-12-05').single();
  expect(data).toEqual({ weight_kg: 43.5, height_cm: 153, sitting_height_cm: 79 });

  await page.getByRole('button', { name: '+ Nova medição' }).click();
  await dialog.getByLabel('Data').fill('2026-12-05');
  await dialog.getByLabel('Peso (kg)').fill('44');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog.getByText('Já há uma medição neste dia.')).toBeVisible();
});

test('a wrong measurement can be corrected or deleted in the panel', async () => {
  const { data: m, error } = await svc.from('body_measurements')
    .insert({ athlete_id: athleteId, date: '2021-01-01', weight_kg: 48, height_cm: 153 }).select('id').single();
  if (error) throw error;
  await page.goto(`/atletas/${athleteId}?tab=biometricos`);
  const row = page.getByRole('row').filter({ hasText: '01/01/2021' });
  await row.getByRole('button', { name: 'Corrigir' }).click();
  const dialog = page.getByRole('dialog');
  await expect(dialog.getByLabel('Peso (kg)')).toHaveValue('48');
  await dialog.getByLabel('Data').fill('2026-11-20');
  await dialog.getByLabel('Peso (kg)').fill('44');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  const fixed = page.getByRole('row').filter({ hasText: '20/11/2026' });
  await expect(fixed).toContainText('44,0');
  await expect(page.getByRole('row').filter({ hasText: '01/01/2021' })).toHaveCount(0);

  await fixed.getByRole('button', { name: 'Eliminar' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Eliminar' }).click();
  await expect(page.getByRole('row').filter({ hasText: '20/11/2026' })).toHaveCount(0);
  const { count } = await svc.from('body_measurements').select('id', { count: 'exact', head: true }).eq('id', m!.id);
  expect(count).toBe(0);
});

test('edit and save: the new phone survives a reload and shows in Histórico', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await page.getByRole('link', { name: 'Editar' }).click();
  await page.getByLabel('Contacto principal').fill('919876543');
  await page.getByRole('button', { name: 'Guardar' }).click();
  await expect(page.getByText('Alterações guardadas.')).toBeVisible();
  await page.reload();
  await expect(page.getByText('919876543')).toBeVisible();

  await page.getByRole('tab', { name: 'Histórico' }).click();
  await expect(page.getByText('Contacto principal: 912000111 → 919876543')).toBeVisible();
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

test('timing and tests tabs', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await page.getByRole('tab', { name: 'Cronometragem' }).click();
  const race = page.getByRole('row').filter({ hasText: `Prova ${tag}` });
  await expect(race).toContainText('06/12/2026');
  await expect(race).toContainText('32:10');
  await expect(race).toContainText('15:30');
  await expect(race).toContainText('7.º / 3.º esc.');

  await page.getByRole('tab', { name: 'Testes' }).click();
  const best = page.getByTestId('test-bests').getByRole('row').filter({ hasText: `50 m livres ${tag}` });
  await expect(best).toContainText('0:41.2'); // latest
  await expect(best).toContainText('0:40.8'); // best
  await expect(best).toContainText('20/11/2026');
  await expect(page.getByText(`Boa passada ${tag}`)).toBeVisible();
});

test('Performance tab: Gráficos de performance, and the PDF export: Simples (latest results) or Performance (history + charts)', async () => {
  await page.goto(`/atletas/${athleteId}?tab=testes`);
  await expect(page.getByRole('heading', { name: 'Gráficos de performance' })).toHaveCount(0);
  await page.getByRole('tab', { name: 'Performance' }).click();
  await expect(page.getByRole('heading', { name: 'Gráficos de performance' })).toBeVisible();
  await expect(page.getByRole('img', { name: new RegExp(`^Gráfico de 50 m livres ${tag}: 2 resultados`) })).toBeVisible();

  await page.getByRole('link', { name: 'Exportar PDF' }).click();
  const report = page.getByTestId('report');
  await expect(report).toContainText('Relatório individual');
  await expect(report).toContainText(`50 m livres ${tag}`);
  await expect(report).toContainText('último 0:41.2 (20/11/2026)');
  await expect(report).toContainText('Assiduidade');
  await expect(report).not.toContainText('Gráficos de performance');
  await expect(page.getByRole('button', { name: 'Guardar PDF / Imprimir' })).toBeVisible();

  await page.getByRole('link', { name: 'Performance', exact: true }).click();
  await expect(report).toContainText('Relatório de performance');
  await expect(report).toContainText('Período: Histórico completo');
  await expect(report).toContainText('melhor 0:40.8 (13/11/2026)');
  await expect(report).toContainText('13/11/2026');
  await expect(report).toContainText('Gráficos de performance');
  await expect(report.getByRole('img', { name: new RegExp(`^Gráfico de 50 m livres ${tag}`) })).toBeVisible();
  await expect(report).not.toContainText('Assiduidade');
  await expect(page).toHaveTitle(new RegExp(`^performance-marta-ficha${tag.toLowerCase()}-`));
  for (const secret of ['123456789', 'Rua Exemplo', `Asma ligeira ${tag}`, '912000111']) {
    await expect(report).not.toContainText(secret);
  }
});

test('a race result can be added, corrected and deleted in the panel', async () => {
  await page.goto(`/atletas/${athleteId}?tab=cronometragem`);
  await page.getByRole('button', { name: '+ Novo resultado' }).click();
  let dialog = page.getByRole('dialog');
  await dialog.getByLabel('Prova').fill(`Aquatlo ${tag}`);
  await dialog.getByLabel('Data').fill('2026-11-29');
  await dialog.getByLabel('Distância').fill('Super Sprint');
  await dialog.getByLabel('Tempo final').fill('24:31');
  await dialog.getByLabel('Natação').fill('5:7x');
  await dialog.getByLabel('Class. geral').fill('7');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog.getByText('Formato: m:ss,d ou h:mm:ss')).toBeVisible(); // nothing saved yet
  await dialog.getByLabel('Natação').fill('5:07,5');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  let row = page.getByRole('row').filter({ hasText: `Aquatlo ${tag}` });
  await expect(row).toContainText('29/11/2026');
  await expect(row).toContainText('24:31');
  await expect(row).toContainText('5:07.5');
  await expect(row).toContainText('7.º');

  await row.getByRole('button', { name: 'Corrigir' }).click();
  dialog = page.getByRole('dialog');
  await expect(dialog.getByLabel('Natação')).toHaveValue('5:07,5');
  await dialog.getByLabel('Tempo final').fill('24:20');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  await expect(row).toContainText('24:20');

  await row.getByRole('button', { name: 'Eliminar' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Eliminar' }).click();
  await expect(row).toHaveCount(0);
  const { count } = await svc.from('race_results').select('id', { count: 'exact', head: true }).eq('event_name', `Aquatlo ${tag}`);
  expect(count).toBe(0);
});

test('a test result and an assessment can be added, corrected and deleted in the panel', async () => {
  await page.goto(`/atletas/${athleteId}?tab=testes`);
  await page.getByRole('button', { name: '+ Novo resultado' }).click();
  let dialog = page.getByRole('dialog');
  await dialog.getByLabel('Teste').selectOption({ label: `50 m livres ${tag}` });
  await dialog.getByLabel('Data').fill('2026-12-04');
  await dialog.getByLabel('Resultado').fill('1:65');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog.getByText('Formato: m:ss,d')).toBeVisible();
  await dialog.getByLabel('Resultado').fill('0:39,9');
  await dialog.getByLabel('Notas').fill(`Partida rápida ${tag}`);
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  let row = page.getByRole('row').filter({ hasText: `Partida rápida ${tag}` });
  await expect(row).toContainText('04/12/2026');
  await expect(row).toContainText('0:39.9');
  await expect(page.getByTestId('test-bests').getByRole('row').filter({ hasText: `50 m livres ${tag}` })).toContainText('0:39.9'); // new best

  await row.getByRole('button', { name: 'Corrigir' }).click();
  dialog = page.getByRole('dialog');
  await expect(dialog.getByLabel('Resultado')).toHaveValue('0:39,9');
  await dialog.getByLabel('Resultado').fill('0:40,1');
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(row).toContainText('0:40.1');
  await row.getByRole('button', { name: 'Eliminar' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Eliminar' }).click();
  await expect(row).toHaveCount(0);

  await page.getByRole('button', { name: '+ Nova avaliação' }).click();
  dialog = page.getByRole('dialog');
  await dialog.getByLabel('Segmento').selectOption({ label: 'Natação' });
  await dialog.getByLabel('Data').fill('2026-12-05');
  await dialog.getByLabel('Avaliação (1 a 5)').selectOption('3');
  await dialog.getByLabel('Comentário').fill(`Viragens a melhorar ${tag}`);
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(dialog).toBeHidden();
  row = page.getByRole('row').filter({ hasText: `Viragens a melhorar ${tag}` });
  await expect(row).toContainText('3/5');
  await row.getByRole('button', { name: 'Corrigir' }).click();
  await page.getByRole('dialog').getByLabel('Avaliação (1 a 5)').selectOption('4');
  await page.getByRole('dialog').getByRole('button', { name: 'Guardar' }).click();
  await expect(row).toContainText('4/5');
  await row.getByRole('button', { name: 'Eliminar' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Eliminar' }).click();
  await expect(row).toHaveCount(0);
  const { count } = await svc.from('assessments').select('id', { count: 'exact', head: true }).like('comment', `%${tag}`).eq('segment', 'natacao');
  expect(count).toBe(0);
});

test('move to another group needs a reason and is in the history', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await page.getByRole('button', { name: 'Mudar de grupo…' }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByLabel('Novo grupo').selectOption(groups[1].id);
  await expect(dialog.getByRole('button', { name: 'Mudar' })).toBeDisabled();
  await dialog.getByLabel('Motivo').fill(`Pedido do treinador ${tag}`);
  await dialog.getByRole('button', { name: 'Mudar' }).click();
  await expect(page.getByTestId('athlete-group')).toHaveText(groups[1].name);
  const { data } = await svc.from('athletes').select('group_id').eq('id', athleteId).single();
  expect(data!.group_id).toBe(groups[1].id);

  await page.getByRole('tab', { name: 'Histórico' }).click();
  await expect(page.getByText(`Mudança de grupo para ${groups[1].name}`)).toBeVisible();
  await expect(page.getByText(`Motivo: Pedido do treinador ${tag}`)).toBeVisible();
});

test('a member-only athlete can be put into a group (and so into the school)', async () => {
  const id = await newAthlete({ first_name: 'Socio', last_name: `So${tag}`, date_of_birth: '1980-01-01', in_school: false, is_member: true });
  await page.goto(`/atletas/${id}`);
  await expect(page.getByTestId('athlete-group')).toHaveText('Sem grupo (só sócio)');
  await page.getByRole('button', { name: 'Pôr num grupo…' }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByLabel('Novo grupo').selectOption(groups[0].id);
  await dialog.getByLabel('Motivo').fill(`Passa a treinar ${tag}`);
  await dialog.getByRole('button', { name: 'Guardar' }).click();
  await expect(page.getByTestId('athlete-group')).toHaveText(groups[0].name);
  const { data } = await svc.from('athletes').select('group_id, in_school, is_member').eq('id', id).single();
  expect(data).toEqual({ group_id: groups[0].id, in_school: true, is_member: true });
});

test('the list selects athletes for bulk deactivation and creates a new one', async () => {
  const a = await newAthlete({ first_name: 'Bulk', last_name: `Um${tag}`, group_id: groups[0].id });
  const b = await newAthlete({ first_name: 'Bulk', last_name: `Dois${tag}`, group_id: groups[0].id });
  await page.goto(`/atletas?q=bulk ${tag}`);
  await page.getByRole('checkbox', { name: `Selecionar Bulk Um${tag}` }).check();
  await page.getByRole('checkbox', { name: `Selecionar Bulk Dois${tag}` }).check();
  await expect(page.getByText('selecionados: 2')).toBeVisible();
  await page.getByRole('button', { name: 'Desativar' }).click();
  await expect(page.getByRole('row').filter({ hasText: `Bulk Um${tag}` })).toContainText('Inativo');
  const { data } = await svc.from('athletes').select('status').in('id', [a, b]);
  expect(data!.map((r) => r.status)).toEqual(['inactive', 'inactive']);

  await page.getByRole('link', { name: '+ Novo atleta' }).click();
  await page.getByLabel('Nome', { exact: true }).fill('Novo');
  await page.getByLabel('Apelido').fill(`Criado${tag}`);
  await page.getByLabel('Grupo').selectOption(groups[0].id);
  await page.getByRole('button', { name: 'Criar ficha' }).click();
  await expect(page.getByRole('heading', { name: `Novo Criado${tag}` })).toBeVisible();
  athleteIds.push(page.url().split('/atletas/')[1].split('?')[0]);
});

test('anonymise asks for the full name, then the list shows "Anónimo"', async () => {
  await page.goto(`/atletas/${athleteId}`);
  await page.getByRole('button', { name: 'Anonimizar…' }).click();
  const dialog = page.getByRole('dialog');
  const confirm = dialog.getByRole('button', { name: 'Anonimizar' });
  await expect(confirm).toBeDisabled();
  await dialog.getByLabel('Nome completo do atleta').fill('Marta');
  await expect(confirm).toBeDisabled();
  await dialog.getByLabel('Nome completo do atleta').fill(`Marta Ficha${tag}`);
  await expect(confirm).toBeEnabled();
  await confirm.click();
  await expect(page).toHaveURL(/\/atletas(\?|$)/);

  await page.goto(`/atletas?q=${athleteId.slice(0, 8)}`);
  await expect(page.getByRole('link', { name: 'Anónimo' })).toHaveAttribute('href', `/atletas/${athleteId}`);
  const { data } = await svc.from('athlete_medical').select('athlete_id').eq('athlete_id', athleteId);
  expect(data).toEqual([]);
});
