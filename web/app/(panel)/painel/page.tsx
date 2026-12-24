import Link from 'next/link';
import { Card } from '@/components/ui/Card';
import { getAdminContext } from '@/lib/auth';
import { daysUntil, lisbonToday, ptDate, ptDateTime } from '@/lib/format';
import { createServerClient } from '@/lib/supabase/server';
import { EXPORTS_PER_DAY_LIMIT, exportAlerts } from '@/lib/export-alerts';

const DOC_LABEL: Record<string, string> = { licence: 'Licença FTP', medical: 'Exame médico (EMD)' };

type Alert = { athlete_id: string; group_id: string; athlete_name: string; kind: string; expiry_date: string; state: string };

export default async function PainelPage() {
  const ctx = await getAdminContext();
  const sb = await createServerClient();
  const since = new Date(Date.now() - 86_400_000).toISOString();
  const [groupsRes, athletesRes, alertsRes, exportRes, weeklyRes, recentExportsRes, profilesRes] = await Promise.all([
    sb.from('groups').select('id, name').eq('active', true).order('sort_order'),
    sb.from('athletes').select('group_id, is_member, in_school').neq('status', 'inactive'),
    sb.from('v_expiry_alerts').select('athlete_id, group_id, athlete_name, kind, expiry_date, state').order('expiry_date'),
    sb.from('audit_log').select('at').eq('action', 'export').is('details->>mode', null).order('at', { ascending: false }).limit(1),
    sb.storage.from('exports').list('weekly', { limit: 1, sortBy: { column: 'name', order: 'desc' } }),
    sb.from('audit_log').select('at, actor').eq('action', 'export').gte('at', since).not('actor', 'is', null),
    sb.from('profiles').select('id, full_name, email'),
  ]);
  const exportFlags = exportAlerts(recentExportsRes.data ?? []);
  const who = new Map((profilesRes.data ?? []).map((p) => [p.id as string, (p.full_name || p.email) as string]));

  const groups = groupsRes.data ?? [];
  const athletes = athletesRes.data ?? [];
  const alerts = (alertsRes.data ?? []) as Alert[];
  const groupName = new Map(groups.map((g) => [g.id, g.name]));
  const perGroup = new Map<string, number>();
  for (const a of athletes) if (a.in_school && a.group_id) perGroup.set(a.group_id, (perGroup.get(a.group_id) ?? 0) + 1);
  const members = athletes.filter((a) => a.is_member && !a.in_school).length;
  const lastExport = exportRes.data?.[0]?.at as string | undefined;
  const lastWeekly = weeklyRes.data?.[0];
  const today = lisbonToday();
  const expired = alerts.filter((a) => a.state === 'expired').length;
  const failed = [groupsRes, athletesRes, alertsRes].some((r) => r.error);

  return (
    <>
      <div className="row">
        <h1>Painel</h1>
        <span className="spacer" />
        <span className="muted">Modo de grupos: <b>{ctx.groupMode === 'open' ? 'aberto' : 'por grupo'}</b></span>
      </div>
      {failed && <p className="error">Não foi possível carregar todos os dados. Recarregue a página.</p>}
      {exportFlags.length > 0 && (
        <div className="error" role="alert" data-testid="export-alert">
          <b>Atenção a exportações (últimas 24 h):</b>
          <ul style={{ margin: '4px 0 0' }}>
            {exportFlags.map((f) => (
              <li key={f.actor}>
                {who.get(f.actor) ?? 'Utilizador desconhecido'}: {f.count} {f.count === 1 ? 'exportação' : 'exportações'}
                {f.reasons.includes('many') && ` (mais de ${EXPORTS_PER_DAY_LIMIT} por dia)`}
                {f.reasons.includes('off_hours') && `, ${f.offHours} fora do horário 07:00–23:00`}
                {' · '}<Link href={`/registo?pessoa=${f.actor}`}>ver registo</Link>
              </li>
            ))}
          </ul>
          <small>Os ficheiros exportados têm dados pessoais de menores. Se não reconhece esta atividade, desative a conta em Treinadores e grupos.</small>
        </div>
      )}

      <div className="grid g4">
        {groups.map((g) => (
          <Card key={g.id} className="statcard" data-testid="group-card">
            <div className="muted">{g.name}</div>
            <div className="stat">{perGroup.get(g.id) ?? 0}</div>
            <Link href={`/atletas?grupo=${g.id}`}>ver atletas</Link>
          </Card>
        ))}
      </div>

      <div className="grid g3">
        <Card className="statcard">
          <div className="muted">Sócios (fora da escola)</div>
          <div className="stat">{members}</div>
        </Card>
        <Card className="statcard">
          <div className="muted">Último export manual</div>
          <div className="stat" style={{ fontSize: 16 }}>{lastExport ? ptDateTime(lastExport) : 'Nenhum'}</div>
        </Card>
        <Card className="statcard">
          <div className="muted">Última cópia semanal</div>
          <div className="stat" style={{ fontSize: 16 }}>
            {lastWeekly?.created_at ? ptDateTime(lastWeekly.created_at) : 'Nenhuma'}
          </div>
          <Link href="/exportar">ver cópias</Link>
        </Card>
      </div>

      <Card className="card-table">
        <div className="row">
          <h2 style={{ margin: 0 }}>Alertas de validade</h2>
          <span className="spacer" />
          {expired > 0 && <span className="chip err">{expired} expirados</span>}
          {alerts.length - expired > 0 && <span className="chip warn">{alerts.length - expired} a expirar ≤30 dias</span>}
        </div>
        {alerts.length === 0 ? (
          <p className="muted">Sem licenças nem exames médicos a expirar nos próximos 30 dias.</p>
        ) : (
          <table>
            <thead>
              <tr><th>Atleta</th><th>Grupo</th><th>Documento</th><th>Validade</th><th>Estado</th></tr>
            </thead>
            <tbody>
              {alerts.map((a) => {
                const days = daysUntil(a.expiry_date, today);
                return (
                  <tr key={`${a.athlete_id}-${a.kind}`}>
                    <td><Link href={`/atletas/${a.athlete_id}`}>{a.athlete_name}</Link></td>
                    <td>{groupName.get(a.group_id) ?? '—'}</td>
                    <td>{DOC_LABEL[a.kind] ?? a.kind}</td>
                    <td>{ptDate(a.expiry_date)}</td>
                    <td>
                      {a.state === 'expired'
                        ? <span className="chip err">Expirado</span>
                        : <span className="chip warn">{days === 0 ? 'Hoje' : days === 1 ? '1 dia' : `${days} dias`}</span>}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        )}
      </Card>
    </>
  );
}
