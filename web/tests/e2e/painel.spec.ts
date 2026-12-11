import { expect, test } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn } from './fixtures';

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });

function isoDay(offset: number): string {
  const d = new Date(Date.now() + offset * 86_400_000);
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Lisbon' }).format(d);
}

test('dashboard shows a card per active group and an expired licence linking to the record', async ({ page }) => {
  const { data: groups } = await svc.from('groups').select('id, name').eq('active', true);
  const g = groups![0];
  const last = `Venc${crypto.randomUUID().slice(0, 6)}`;
  const { data: ath, error } = await svc.from('athletes')
    .insert({ first_name: 'Teste', last_name: last, group_id: g.id, licence_expiry: isoDay(-1) })
    .select('id').single();
  if (error) throw error;

  const admin = await makeUser('admin');
  await page.goto('/entrar');
  await signIn(page, admin);
  await enrolTotp(page);
  await expect(page.getByRole('heading', { name: 'Painel' })).toBeVisible();

  // Each active group has its card (other tests may add groups meanwhile, so no exact total).
  for (const grp of groups!) {
    await expect(page.getByTestId('group-card').filter({ hasText: grp.name }).first()).toBeVisible();
  }
  const row = page.getByRole('row').filter({ hasText: last });
  await expect(row.getByText('Expirado', { exact: true })).toBeVisible();
  await expect(row.getByText('Licença FTP')).toBeVisible();
  await expect(row.getByRole('link', { name: `Teste ${last}` })).toHaveAttribute('href', `/atletas/${ath!.id}`);
});
