// Screenshots every wireframe screen (and each tab of the athlete records) for the client PDF.
const { chromium } = require('playwright');
const path = require('path');
const { pathToFileURL } = require('url');
// Page names come only from the constant lists below; anything else is refused.
const SAFE = /^[a-z0-9-]+$/;
const pageUrl = (kind, name, query) => {
  if (!['web', 'app'].includes(kind) || !SAFE.test(name) || !['', '?mode=by_group'].includes(query)) throw new Error(`bad page ${kind}/${name}`);
  const file = path.resolve(ROOT, kind, `${name}.html`); // nosemgrep: path-join-resolve-traversal -- constant names, validated above
  if (!file.startsWith(ROOT + path.sep)) throw new Error('outside wireframes');
  return pathToFileURL(file).href + query;
};
const ROOT = '/home/user/gestor_associacoes/docs/wireframes';
const OUT = '/tmp/claude-0/s/606473803832/scratchpad/pdfwf/shots';
const web = ['login','login-totp','dashboard','atletas','atleta','horario','treinadores','importar-1-ficheiro','importar-2-colunas',
  'importar-3-previsao','importar-4-concluido','exportar','registo','definicoes','mudancas-grupo'];
const app = ['setup','login','mudar-password','bloqueio','semana','atletas','atleta','testes-lote','presencas','alertas','relatorio','exportar'];
(async () => {
  const b = await chromium.launch();
  const errors = [];
  const shoot = async (kind, name, { tab, query = '' } = {}) => {
    const p = await b.newPage({ viewport: { width: kind === 'web' ? 1280 : 480, height: 900 }, deviceScaleFactor: 2 });
    p.on('pageerror', e => errors.push(`${kind}/${name}: ${e.message}`));
    await p.goto(pageUrl(kind, name, query)); // nosemgrep: playwright-goto-injection -- local file URL from pageUrl()
    if (tab) await p.click(`button[data-tab="${tab}"]`);
    const file = `${OUT}/${kind}-${name}${tab ? '-' + tab : ''}${query ? '-bygroup' : ''}.png`;
    if (kind === 'app') {
      await p.addStyleTag({ content: '.phone{height:auto!important}.phone .body{overflow:visible!important;flex:none}' });
      await p.locator('.phone').screenshot({ path: file });
    } else {
      await p.screenshot({ path: file, fullPage: true });
    }
    await p.close();
  };
  for (const n of web) if (n !== 'atleta') await shoot('web', n);
  for (const t of ['t1','t2','t3','t4','t5','t6']) await shoot('web', 'atleta', { tab: t });
  await shoot('web', 'mudancas-grupo', { query: '?mode=by_group' });
  for (const n of app) if (n !== 'atleta') await shoot('app', n);
  for (const t of ['a1','a2','a3','a4']) await shoot('app', 'atleta', { tab: t });
  await b.close();
  console.log('errors:', errors.length ? errors : 'none');
})();
