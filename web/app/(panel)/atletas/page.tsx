import Link from 'next/link';
import { Card } from '@/components/ui/Card';
import { type AthleteRow, filterAthletes, parseFilters } from '@/lib/athletes-filter';
import { escalaoFor, type Escalao } from '@/lib/escalao';
import { athleteName } from '@/lib/athlete-format';
import { daysUntil, lisbonToday, ptDate } from '@/lib/format';
import { getStaffContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { BulkBar, SelectAll } from './_components/BulkBar';

const STATUS: Record<AthleteRow['status'], { label: string; cls: string }> = {
  active: { label: 'Ativo', cls: 'chip ok' },
  injured: { label: 'Lesionado', cls: 'chip warn' },
  inactive: { label: 'Inativo', cls: 'chip' },
};

function Validity({ day, today }: { day: string | null; today: string }) {
  if (!day) return <>—</>;
  const d = daysUntil(day, today);
  if (d < 0) return <span className="chip err">Expirado</span>;
  if (d <= 30) return <span className="chip warn">{ptDate(day)}</span>;
  return <>{ptDate(day)}</>;
}

export default async function AtletasPage({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const { role } = await getStaffContext();
  const admin = role === 'admin';
  const f = parseFilters(await searchParams);
  const sb = await createServerClient();
  const [athRes, groupsRes, alertsRes, escRes] = await Promise.all([
    sb.from('athletes').select('id, first_name, last_name, date_of_birth, group_id, status, is_member, in_school, ftp_licence, membership_number, licence_expiry, medical_exam_expiry'),
    sb.from('groups').select('id, name').eq('active', true).order('sort_order'),
    sb.from('v_expiry_alerts').select('athlete_id'),
    sb.from('escaloes').select('name, ages').order('sort_order'),
  ]);
  const all = (athRes.data ?? []) as AthleteRow[];
  const groups = groupsRes.data ?? [];
  const groupName = new Map(groups.map((g) => [g.id, g.name]));
  const alertIds = new Set((alertsRes.data ?? []).map((a) => a.athlete_id as string));
  const escaloes = (escRes.data ?? []) as Escalao[];
  const today = lisbonToday();
  const season = Number(today.slice(0, 4));
  const rows = filterAthletes(all, f, alertIds).sort((a, b) =>
    `${a.first_name} ${a.last_name}`.localeCompare(`${b.first_name} ${b.last_name}`, 'pt'));

  return (
    <>
      <div className="row">
        <h1>Atletas</h1>
        <span className="spacer" />
        {admin && (
          <>
            <Link className="btn" href="/importar">Importar</Link>
            <Link className="btn" href="/exportar">Exportar</Link>
            <Link className="btn primary" href="/atletas/novo">+ Novo atleta</Link>
          </>
        )}
      </div>
      {athRes.error && <p className="error">Não foi possível carregar os atletas. Recarregue a página.</p>}

      <Card>
        <form className="filters" method="get" action="/atletas">
          <label className="grow">Pesquisar
            <input name="q" defaultValue={f.q} placeholder="Nome, licença FTP ou n.º de sócio" type="search" />
          </label>
          <label>Grupo
            <select name="grupo" defaultValue={f.grupo}>
              <option value="">Todos os grupos</option>
              {groups.map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
              <option value="sem">Sem grupo (só sócios)</option>
            </select>
          </label>
          <label>Sócio / escola
            <select name="tipo" defaultValue={f.tipo}>
              <option value="">Sócios e escola</option>
              <option value="escola">Escola</option>
              <option value="socios">Sócios</option>
              <option value="ambos">Sócio e escola</option>
            </select>
          </label>
          <label>Estado
            <select name="estado" defaultValue={f.estado}>
              <option value="">Todos os estados</option>
              <option value="active">Ativo</option>
              <option value="injured">Lesionado</option>
              <option value="inactive">Inativo</option>
            </select>
          </label>
          <label className="check"><input type="checkbox" name="alertas" value="1" defaultChecked={f.alertas} /> Só com alertas</label>
          <button className="btn primary" type="submit">Filtrar</button>
          <Link className="btn" href="/atletas">Limpar</Link>
        </form>
      </Card>

      {rows.length === 0 ? (
        <p className="muted">Nenhum atleta corresponde aos filtros.</p>
      ) : (
        <table>
          <thead>
            <tr>{admin && <th><SelectAll /></th>}<th>Nome</th><th>Ano nasc.</th><th>Grupo</th><th>Escalão FTP</th><th>Sócio</th><th>Escola</th><th>Estado</th><th>Licença</th><th>Exame médico</th></tr>
          </thead>
          <tbody>
            {rows.map((a) => (
              <tr key={a.id}>
                {admin && <td><input type="checkbox" name="ids" value={a.id} form="bulk" aria-label={`Selecionar ${athleteName(a)}`} /></td>}
                <td><Link href={`/atletas/${a.id}`}>{athleteName(a)}</Link></td>
                <td>{a.date_of_birth?.slice(0, 4) ?? '—'}</td>
                <td>{a.group_id ? groupName.get(a.group_id) ?? '—' : '—'}</td>
                <td>{escalaoFor(a.date_of_birth, season, escaloes) ?? '—'}</td>
                <td>{a.is_member ? '✓' : '—'}</td>
                <td>{a.in_school ? '✓' : '—'}</td>
                <td><span className={STATUS[a.status].cls}>{STATUS[a.status].label}</span></td>
                <td><Validity day={a.licence_expiry} today={today} /></td>
                <td><Validity day={a.medical_exam_expiry} today={today} /></td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
      {admin && <BulkBar shown={rows.length} total={all.length} groups={groups} />}
    </>
  );
}
