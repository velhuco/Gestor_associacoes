import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { buildXlsx } from '../fixtures/xlsx';
import { enrolTotp, makeUser, signIn } from './fixtures';

// Fictional people only; every name carries a random tag so parallel runs on the shared database never collide.
const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
const tag = `Imp${crypto.randomUUID().slice(0, 6)}`;
let groupName = '';

test.beforeAll(async () => {
  const { data: groups } = await svc.from('groups').select('id, name').eq('active', true).order('sort_order');
  groupName = groups![1].name;
  const { error } = await svc.from('athletes').insert({
    first_name: 'Existente', last_name: tag, date_of_birth: '2014-07-01', group_id: groups![0].id, phone: '912000000',
  });
  if (error) throw error;
});

test.afterAll(async () => {
  await svc.from('athletes').delete().like('last_name', `%${tag}%`);
});

async function asAdmin(page: Page) {
  const admin = await makeUser('admin');
  await page.goto('/entrar?voltar=/importar');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Importar dados' })).toBeVisible();
}

test('a file with errors cannot be saved; a clean file is saved and logged', async ({ page }) => {
  test.setTimeout(120_000);
  await asAdmin(page);

  // Step 1: an .xlsx with an empty row 3, an update, an impossible date and a column nobody knows.
  const xlsx = buildXlsx([{ name: 'Folha1', rows: [
    ['Nome', 'Apelido', 'Data_Nascimento', 'Grupo', 'Obs. internas'],
    ['Nova', tag, '03/02/2016', groupName, 'x'],
    null,
    ['Existente', tag, new Date(Date.UTC(2014, 6, 1)), '', ''],
    ['Errada', tag, '31/02/2014', groupName, ''],
  ] }]);
  await expect(page.getByLabel('O que vai importar?')).toHaveValue('athletes');
  await page.getByLabel('Ficheiro (.xlsx ou .csv)').setInputFiles({
    name: 'lista_teste.xlsx', mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', buffer: Buffer.from(xlsx),
  });
  await expect(page.getByText('Folha1 (3 linhas)')).toBeVisible();
  await page.getByRole('button', { name: 'Seguinte' }).click();

  // Step 2: only the columns that need a decision are listed.
  const unmatched = page.getByTestId('unmatched');
  await expect(unmatched.getByRole('cell', { name: 'Obs. internas' })).toBeVisible();
  await expect(unmatched.getByRole('cell', { name: 'Data_Nascimento' })).toHaveCount(0);
  await expect(page.getByText('4 colunas associadas automaticamente')).toBeVisible();
  await page.getByRole('button', { name: 'Simular importação' }).click();

  // Step 3: chips, per-row messages on spreadsheet line numbers, and saving blocked.
  await expect(page.getByText('Novo: 1')).toBeVisible();
  await expect(page.getByText('Atualizar: 1')).toBeVisible();
  await expect(page.getByText('Erro: 1')).toBeVisible();
  const bad = page.getByRole('row').filter({ hasText: `Errada ${tag}` });
  await expect(bad.getByRole('cell').first()).toHaveText('5');
  await expect(bad.getByText('Erro', { exact: true })).toBeVisible();
  await expect(bad.getByText('Data inválida: 31/02/2014')).toBeVisible();
  await expect(page.getByRole('row').filter({ hasText: `Existente ${tag}` }).getByText('Atualizar', { exact: true })).toBeVisible();
  await expect(page.getByRole('row').filter({ hasText: `Nova ${tag}` }).getByText('Novo', { exact: true })).toBeVisible();
  const save = page.getByRole('button', { name: /^Gravar/ });
  await expect(save).toBeDisabled();
  await expect(page.getByText('Corrija os erros no ficheiro e volte a carregar')).toBeVisible();

  // Back to step 1 with a clean .csv (Windows Excel style: semicolons).
  await page.getByRole('button', { name: 'Carregar outro ficheiro' }).click();
  const csv = [
    'Nome;Apelido;Data de nascimento;Grupo;Telemóvel',
    `Limpa;${tag};05/03/2015;${groupName};912000001`,
    `Outra;${tag};2015-04-06;${groupName};912000002`,
  ].join('\r\n');
  await page.getByLabel('Ficheiro (.xlsx ou .csv)').setInputFiles({ name: 'limpo_teste.csv', mimeType: 'text/csv', buffer: Buffer.from(csv) });
  await page.getByRole('button', { name: 'Seguinte' }).click();
  await expect(page.getByText('Todas as colunas foram associadas automaticamente.')).toBeVisible();
  await page.getByRole('button', { name: 'Simular importação' }).click();
  await expect(page.getByText('Novo: 2')).toBeVisible();
  await expect(page.getByText('Erro: 0')).toBeVisible();
  await page.getByRole('button', { name: 'Gravar 2 linhas' }).click();

  // Step 4: counts, and the import heads the history.
  await expect(page.getByRole('heading', { name: 'Importação concluída' })).toBeVisible();
  const summary = page.getByTestId('import-summary');
  await expect(summary).toContainText('Novos atletas2');
  await expect(summary).toContainText('Atualizados0');
  await expect(summary).toContainText('limpo_teste.csv');
  const first = page.getByTestId('import-history').getByRole('row').nth(1);
  await expect(first).toContainText('Atletas');
  await expect(first.getByRole('cell').nth(2)).toHaveText('2');

  const { data } = await svc.from('athletes').select('first_name, date_of_birth, phone').eq('last_name', tag).order('first_name');
  expect(data).toEqual([
    { first_name: 'Existente', date_of_birth: '2014-07-01', phone: '912000000' },
    { first_name: 'Limpa', date_of_birth: '2015-03-05', phone: '912000001' },
    { first_name: 'Outra', date_of_birth: '2015-04-06', phone: '912000002' },
  ]);
});
