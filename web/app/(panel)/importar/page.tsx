import { getAdminContext } from '@/lib/auth';
import { ptDateTime } from '@/lib/format';
import { KINDS, kindLabel, type ImportKind } from '@/lib/import/kinds';
import type { HeaderAlias, ImportColumn } from '@/lib/import/map';
import { createServerClient } from '@/lib/supabase/server';
import { Wizard } from './wizard';

type LogRow = { id: number; at: string; actor: string | null; details: { kind?: string; inserted?: number; updated?: number } | null };

export default async function ImportarPage() {
  const ctx = await getAdminContext();
  const sb = await createServerClient();
  const [colRes, aliasRes, groupsRes, logRes] = await Promise.all([
    Promise.all(KINDS.map((k) => sb.rpc('import_columns', { p_kind: k.kind }))),
    sb.rpc('import_header_aliases'),
    sb.from('groups').select('id, name').order('sort_order'),
    sb.from('audit_log').select('id, at, actor, details').eq('action', 'import').order('at', { ascending: false }).limit(10),
  ]);
  const columns = Object.fromEntries(KINDS.map((k, i) => [k.kind, (colRes[i].data ?? []) as ImportColumn[]])) as Record<ImportKind, ImportColumn[]>;
  const history = (logRes.data ?? []) as LogRow[];
  const actorIds = [...new Set(history.map((h) => h.actor).filter((a): a is string => !!a))];
  const { data: people } = actorIds.length
    ? await sb.from('profiles').select('id, full_name, email').in('id', actorIds)
    : { data: [] as { id: string; full_name: string | null; email: string | null }[] };
  const who = new Map((people ?? []).map((p) => [p.id, p.full_name || p.email || '—']));
  const failed = colRes.some((r) => r.error) || aliasRes.error;

  return (
    <>
      <h1>Importar dados</h1>
      {failed && <p className="error">Não foi possível carregar as colunas de importação. Recarregue a página.</p>}
      <Wizard
        columns={columns}
        aliases={(aliasRes.data ?? []) as HeaderAlias[]}
        groups={groupsRes.data ?? []}
        adminName={ctx.fullName}
        groupMode={ctx.groupMode}
      />
      <section className="card-table" aria-labelledby="hist">
        <h2 id="hist">Importações anteriores</h2>
        {history.length === 0 ? (
          <p className="muted">Ainda não foi feita nenhuma importação.</p>
        ) : (
          <table data-testid="import-history">
            <thead><tr><th>Data</th><th>Tipo</th><th>Linhas</th><th>Por</th></tr></thead>
            <tbody>
              {history.map((h) => (
                <tr key={h.id}>
                  <td>{ptDateTime(h.at)}</td>
                  <td>{kindLabel(h.details?.kind ?? '')}</td>
                  <td>{(h.details?.inserted ?? 0) + (h.details?.updated ?? 0)}</td>
                  <td>{h.actor ? who.get(h.actor) ?? '—' : '—'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </section>
    </>
  );
}
