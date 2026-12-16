import { expect, test, type Page } from '@playwright/test';
import { createClient } from '@supabase/supabase-js';
import { enrolTotp, makeUser, signIn } from './fixtures';

// The admin also uses the panel from a phone (iPhone 13/14 width).
test.use({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });

const svc = createClient(process.env.API_URL!, process.env.SERVICE_ROLE_KEY!, { auth: { persistSession: false } });
// Same pages as components/Nav.tsx.
const PAGES = ['/painel', '/atletas', '/horario', '/treinadores', '/importar', '/exportar', '/registo', '/mudancas-grupo', '/definicoes'];
const SHOTS = process.env.MOBILE_SHOTS; // optional folder for screenshots to review by eye

async function noSideways(page: Page, where: string) {
  // Compare with the screen, not innerWidth: a phone browser widens its layout to fit content that is too wide.
  const { doc, culprits } = await page.evaluate(() => {
    const doc = Math.max(document.documentElement.scrollWidth, document.body.scrollWidth);
    // Outermost elements that stick out past the right edge, to say what to fix.
    const out = [...document.querySelectorAll('main *')].filter((el) => el.getBoundingClientRect().right > 392
      && !(el.parentElement && el.parentElement.getBoundingClientRect().right > 392));
    return { doc, culprits: out.slice(0, 4).map((el) => `${el.tagName.toLowerCase()}.${el.className} «${(el.textContent ?? '').trim().slice(0, 40)}»`) };
  });
  expect.soft(doc, `${where}: page is ${doc}px wide on a 390px screen; ${culprits.join(' | ')}`).toBeLessThanOrEqual(391);
}

test('every panel page fits a phone screen, with the menu behind a button', async ({ page }) => {
  test.setTimeout(120_000);
  const { data: g } = await svc.from('groups').select('id').eq('active', true).limit(1).single();
  const last = `Movel${crypto.randomUUID().slice(0, 6)}`;
  const { data: ath, error } = await svc.from('athletes')
    .insert({ first_name: 'Teste', last_name: last, group_id: g!.id, date_of_birth: '2014-03-03' }).select('id').single();
  if (error) throw error;
  const { data: slot, error: e2 } = await svc.from('training_slots')
    .insert({ group_id: g!.id, weekday: 2, start_time: '18:30', duration_minutes: 75, segment: 'natacao', location: 'Piscina Municipal' })
    .select('id').single();
  if (e2) throw e2;
  try {
    const admin = await makeUser('admin');
    await page.goto('/entrar');
    await noSideways(page, '/entrar');
    await signIn(page, admin);
    await enrolTotp(page);
    await expect(page.getByRole('heading', { name: 'Painel', level: 1 })).toBeVisible();

    const main = page.locator('main');
    for (const path of [...PAGES, `/atletas/${ath!.id}`]) {
      await page.goto(path);
      await expect(page.locator('h1').first()).toBeVisible();
      await noSideways(page, path);
      expect.soft((await main.boundingBox())!.width, `${path}: content width`).toBeGreaterThanOrEqual(370);
      if (SHOTS) await page.screenshot({ path: `${SHOTS}${path.replace(/\//g, '_')}.png`, fullPage: true });
    }

    // Menu: folded on a phone, opens from a button, closes after choosing a page.
    const menu = page.getByRole('button', { name: 'Menu' });
    await expect(menu).toBeVisible();
    await expect(page.getByRole('link', { name: 'Treinadores e grupos' })).toBeHidden();
    await menu.click();
    await page.getByRole('link', { name: 'Treinadores e grupos' }).click();
    await expect(page).toHaveURL(/\/treinadores$/);
    await expect(page.getByRole('link', { name: 'Treinadores e grupos' })).toBeHidden();

    // Timetable: on a phone the slot is a readable card, not a sliver of a 7-column grid.
    await page.goto('/horario');
    const card = page.getByRole('link', { name: /18:30.*19:45/ }).first();
    await expect(card).toBeVisible();
    expect((await card.boundingBox())!.width).toBeGreaterThanOrEqual(250);
  } finally {
    await svc.from('training_slots').delete().eq('id', slot!.id);
    await svc.from('athletes').delete().eq('id', ath!.id);
  }
});
