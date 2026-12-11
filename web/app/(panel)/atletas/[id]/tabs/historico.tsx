import Link from 'next/link';
import { type AuditEntry, describeAudit } from '@/lib/athlete-history';
import { ptDateTime } from '@/lib/format';
import { createServerClient } from '@/lib/supabase/server';
import s from '../page.module.css';

/** Changes to this record (rows whose row_id is the athlete) and events about it (details.athlete_id), newest first. */
export async function HistoricoTab({ id, groupName, hideValues }: { id: string; groupName: Map<string, string>; hideValues: boolean }) {
  const sb = await createServerClient();
  const { data, error } = await sb.from('audit_log')
    .select('id, at, actor, action, table_name, row_id, details')
    .or(`row_id.eq.${id},details->>athlete_id.eq.${id}`)
    .order('at', { ascending: false }).order('id', { ascending: false }).limit(300);
  if (error) return <p className="error">Não foi possível carregar o histórico.</p>;
  const entries = (data ?? []) as AuditEntry[];
  const actorIds = [...new Set(entries.map((e) => e.actor).filter((a): a is string => !!a))];
  const { data: people } = actorIds.length ? await sb.from('profiles').select('id, full_name, email').in('id', actorIds) : { data: [] };
  const actorName = new Map((people ?? []).map((p) => [p.id as string, (p.full_name || p.email || '—') as string]));
  const items = entries
    .map((e) => ({ e, item: describeAudit(e, { groupName: (g) => groupName.get(g), hideValues }) }))
    .filter((x) => x.item);

  return (
    <>
      <p className="muted">Alterações a esta ficha (do <Link href="/registo">registo de alterações</Link>).</p>
      {items.length === 0 ? <p className="muted">Sem alterações registadas.</p> : (
        <table>
          <thead><tr><th>Quando</th><th>Quem</th><th>O quê</th></tr></thead>
          <tbody>
            {items.map(({ e, item }) => (
              <tr key={e.id}>
                <td style={{ whiteSpace: 'nowrap' }}>{ptDateTime(e.at)}</td>
                <td>{e.actor ? actorName.get(e.actor) ?? '—' : 'Sistema'}</td>
                <td>
                  <b>{item!.title}</b>
                  {item!.lines.length > 0 && <ul className={s.lines}>{item!.lines.map((l, i) => <li key={i}>{l}</li>)}</ul>}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
