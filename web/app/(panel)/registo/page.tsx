import Link from 'next/link';
import { Card } from '@/components/ui/Card';
import { ptDateTime } from '@/lib/format';
import { getAdminContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { ACTIONS, actionLabel, DAY, lisbonEndOfDay, lisbonStartOfDay, recordLabel, summarize } from './log';

const PAGE = 50;
const UUID = /^[0-9a-f-]{36}$/i;

type SP = Record<string, string | string[] | undefined>;
const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? '';

export default async function RegistoPage({ searchParams }: { searchParams: Promise<SP> }) {
  await getAdminContext();
  const sp = await searchParams;
  const f = {
    pessoa: one(sp.pessoa), acao: one(sp.acao), de: one(sp.de), ate: one(sp.ate),
    pagina: Math.max(1, Number.parseInt(one(sp.pagina), 10) || 1),
  };
  const sb = await createServerClient();

  let q = sb.from('audit_log').select('id, at, actor, action, table_name, row_id, details', { count: 'exact' });
  if (f.pessoa === 'sistema') q = q.is('actor', null);
  else if (UUID.test(f.pessoa)) q = q.eq('actor', f.pessoa);
  if (f.acao) q = q.eq('action', f.acao);
  if (DAY.test(f.de)) q = q.gte('at', lisbonStartOfDay(f.de).toISOString());
  if (DAY.test(f.ate)) q = q.lt('at', lisbonEndOfDay(f.ate).toISOString());
  const from = (f.pagina - 1) * PAGE;
  const [logRes, peopleRes] = await Promise.all([
    q.order('at', { ascending: false }).order('id', { ascending: false }).range(from, from + PAGE - 1),
    sb.from('profiles').select('id, full_name, email').order('full_name'),
  ]);
  const rows = logRes.data ?? [];
  const total = logRes.count ?? rows.length;
  const people = peopleRes.data ?? [];
  const who = new Map(people.map((p) => [p.id as string, (p.full_name || p.email || '') as string]));

  const link = (pagina: number) => {
    const p = new URLSearchParams();
    for (const [k, v] of Object.entries({ pessoa: f.pessoa, acao: f.acao, de: f.de, ate: f.ate })) if (v) p.set(k, v);
    if (pagina > 1) p.set('pagina', String(pagina));
    const s = p.toString();
    return s ? `/registo?${s}` : '/registo';
  };

  return (
    <>
      <h1>Registo de alterações</h1>
      <Card>
        <form className="filters" method="get" action="/registo">
          <label>Pessoa
            <select name="pessoa" defaultValue={f.pessoa}>
              <option value="">Todas as pessoas</option>
              {people.map((p) => <option key={p.id} value={p.id}>{p.full_name || p.email}</option>)}
              <option value="sistema">Sistema (automático)</option>
            </select>
          </label>
          <label>Ação
            <select name="acao" defaultValue={f.acao}>
              <option value="">Todas as ações</option>
              {Object.entries(ACTIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </label>
          <label>De<input type="date" name="de" defaultValue={f.de} /></label>
          <label>Até<input type="date" name="ate" defaultValue={f.ate} /></label>
          <button className="btn primary" type="submit">Filtrar</button>
          <Link className="btn" href="/registo">Limpar</Link>
        </form>
      </Card>

      {logRes.error && <p className="error">Não foi possível carregar o registo. Recarregue a página.</p>}
      {rows.length === 0 ? (
        <p className="muted">Nenhuma entrada corresponde aos filtros.</p>
      ) : (
        <table>
          <thead><tr><th>Quando</th><th>Quem</th><th>Ação</th><th>Tabela</th><th>Registo</th><th>Detalhe</th></tr></thead>
          <tbody>
            {rows.map((r) => (
              <tr key={r.id}>
                <td>{ptDateTime(r.at)}</td>
                <td>{r.actor ? who.get(r.actor) ?? '—' : 'Sistema'}</td>
                <td>{actionLabel(r.action)}</td>
                <td>{r.table_name ?? '—'}</td>
                <td>{recordLabel(r.details) || '—'}</td>
                <td style={{ overflowWrap: 'anywhere' }}>{summarize(r.action, r.details) || '—'}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
      <div className="row" style={{ marginTop: 10 }}>
        <span className="muted">
          {total === 0 ? 'Mostrando 0' : `Mostrando ${from + 1}–${from + rows.length} de ${total.toLocaleString('pt-PT')}`}
        </span>
        <span className="spacer" />
        {f.pagina > 1 && <Link className="btn" href={link(f.pagina - 1)}>‹ Anteriores</Link>}
        {from + rows.length < total && <Link className="btn" href={link(f.pagina + 1)}>Seguintes ›</Link>}
      </div>
    </>
  );
}
