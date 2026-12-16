import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });

async function asAdmin(page: Page) {
  const admin = await makeUser('admin');
  await page.goto('/entrar?voltar=/mudancas-grupo');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: /Mudanças de grupo/, level: 1 })).toBeVisible();
}

const NOTICE = 'Indisponível no modo aberto.';

test('the page follows the current group mode', async ({ page }) => {
  const { data: club } = await svc.from('club_settings').select('group_mode').single();
  await asAdmin(page);
  if (club!.group_mode === 'open') {
    await expect(page.getByText(NOTICE)).toBeVisible();
    await expect(page.getByRole('button', { name: /Confirmar/ })).toHaveCount(0);
  } else {
    await expect(page.getByText(NOTICE)).toHaveCount(0);
  }
});

test('open mode shows the disabled notice; by_group previews the moves (club-wide)', async ({ page }) => {
  test.skip(!process.env.E2E_CLUB_WIDE, 'changes club-wide settings; run alone');
  const { data: before } = await svc.from('club_settings').select('group_mode').single();
  const { data: groups } = await svc.from('groups').select('id, name').in('name', ['Formação', 'Iniciação 1']);
  const formacao = groups!.find((g) => g.name === 'Formação')!.id;
  const last = `Epoca${crypto.randomUUID().slice(0, 6)}`;
  // Born 2019: age 7 in season 2026 → Iniciação 1 by the seeded age rule; placed in Formação.
  const { data: ath, error } = await svc.from('athletes')
    .insert({ first_name: 'Teste', last_name: last, date_of_birth: '2019-05-05', group_id: formacao }).select('id').single();
  if (error) throw error;
  try {
    await svc.from('club_settings').update({ group_mode: 'open' }).eq('id', true);
    await asAdmin(page);
    await expect(page.getByText(NOTICE)).toBeVisible();
    await expect(page.getByRole('link', { name: 'Definições do clube' }).last()).toBeVisible();

    await svc.from('club_settings').update({ group_mode: 'by_group' }).eq('id', true);
    await page.reload();
    await expect(page.getByText(NOTICE)).toHaveCount(0);
    const row = page.getByRole('row').filter({ hasText: `Teste ${last}` });
    await expect(row.getByText('Formação', { exact: true })).toBeVisible();
    await expect(row.getByText('Iniciação 1', { exact: true })).toBeVisible();
    const tick = row.getByRole('checkbox');
    await expect(tick).toBeChecked();

    // Unticking an age move needs a reason (checked before anything is sent to the server).
    await tick.uncheck();
    await page.getByRole('button', { name: /Confirmar/ }).click();
    await expect(page.getByText(`Indique o motivo para: Teste ${last}`)).toBeVisible();
  } finally {
    await svc.from('club_settings').update({ group_mode: before!.group_mode }).eq('id', true);
    await svc.from('athletes').delete().eq('id', ath!.id);
  }
});
