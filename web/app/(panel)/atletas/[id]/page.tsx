import Link from 'next/link';
import { notFound } from 'next/navigation';
import { escalaoFor, type Escalao } from '@/lib/escalao';
import { athleteName, isAnonymised } from '@/lib/athlete-format';
import { daysUntil, lisbonToday } from '@/lib/format';
import { getStaffContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { AnonymiseButton } from './AnonymiseButton';
import s from './page.module.css';
import { AssiduidadeTab } from './tabs/assiduidade';
import { BiometricosTab } from './tabs/biometricos';
import { CronometragemTab } from './tabs/cronometragem';
import { DadosTab, type AthleteRecord, type GroupException } from './tabs/dados';
import { HistoricoTab } from './tabs/historico';
import { PerformanceTab } from './tabs/performance';
import { TestesTab } from './tabs/testes';

const TABS = [
  { key: 'dados', label: 'Dados pessoais' },
  { key: 'assiduidade', label: 'Assiduidade' },
  { key: 'biometricos', label: 'Dados biométricos' },
  { key: 'cronometragem', label: 'Cronometragem' },
  { key: 'testes', label: 'Testes' },
  { key: 'performance', label: 'Performance' },
  { key: 'historico', label: 'Histórico' },
] as const;
type TabKey = (typeof TABS)[number]['key'];

const STATUS: Record<string, { label: string; cls: string }> = {
  active: { label: 'Ativo', cls: 'chip ok' },
  injured: { label: 'Lesionado', cls: 'chip warn' },
  inactive: { label: 'Inativo', cls: 'chip' },
};

function expiryChip(label: string, day: string | null, today: string) {
  if (!day) return null;
  const d = daysUntil(day, today);
  if (d < 0) return <span className="chip err">{label} expirado</span>;
  if (d <= 30) return <span className="chip warn">{label} a expirar</span>;
  return null;
}

type Params = Record<string, string | string[] | undefined>;
const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? '';

export default async function AtletaPage({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<Params> }) {
  const { id } = await params;
  const sp = await searchParams;
  if (!/^[0-9a-f-]{36}$/i.test(id)) notFound();
  const { role } = await getStaffContext();
  const admin = role === 'admin';
  // The change log is read by admins only (RLS on audit_log), so coaches do not get the tab.
  const tabs = admin ? TABS : TABS.filter((t) => t.key !== 'historico');
  const tab: TabKey = tabs.some((t) => t.key === one(sp.tab)) ? (one(sp.tab) as TabKey) : 'dados';

  const sb = await createServerClient();
  const [athRes, privRes, groupsRes, excRes, escRes] = await Promise.all([
    sb.from('athletes').select('*').eq('id', id).maybeSingle(),
    sb.from('athlete_private').select('*').eq('athlete_id', id).maybeSingle(),
    sb.from('groups').select('id, name, active').order('sort_order'),
    sb.from('group_exceptions').select('kind, target_group_id, reason').eq('athlete_id', id).eq('active', true).maybeSingle(),
    sb.from('escaloes').select('name, ages').order('sort_order'),
  ]);
  if (athRes.error) return <p className="error">Não foi possível carregar a ficha. Recarregue a página.</p>;
  if (!athRes.data) notFound();
  const a = athRes.data as AthleteRecord;
  const groups = (groupsRes.data ?? []) as { id: string; name: string; active: boolean }[];
  const groupName = new Map(groups.map((g) => [g.id, g.name]));
  const today = lisbonToday();
  const escalao = escalaoFor(a.date_of_birth, Number(today.slice(0, 4)), (escRes.data ?? []) as Escalao[]);
  const anon = isAnonymised(a);
  const name = athleteName(a);
  const subtitle = [
    a.date_of_birth?.slice(0, 4), a.sex, a.group_id ? groupName.get(a.group_id) : 'Sem grupo', escalao,
    a.ftp_licence ? `Licença FTP ${a.ftp_licence}` : null,
  ].filter(Boolean).join(' · ');

  return (
    <>
      <p className="muted"><Link href="/atletas">Atletas</Link> › {name}</p>
      <div className="row">
        <div className={s.avatar} aria-hidden />
        <div>
          <h1 className={s.title}>{name}</h1>
          <span className="muted">{subtitle}</span>
        </div>
        <span className={STATUS[a.status]?.cls ?? 'chip'}>{STATUS[a.status]?.label ?? a.status}</span>
        {a.in_school && <span className="chip">Escola</span>}
        {a.is_member && <span className="chip">Sócio</span>}
        {expiryChip('Licença', a.licence_expiry, today)}
        {expiryChip('Exame médico', a.medical_exam_expiry, today)}
        <span className="spacer" />
        {!anon && <Link className="btn" href={`/atletas/${id}?tab=dados&editar=1`}>Editar</Link>}
        {!anon && admin && <AnonymiseButton id={id} fullName={`${a.first_name} ${a.last_name}`} />}
      </div>

      <div className={s.tabs} role="tablist" aria-label="Separadores da ficha">
        {tabs.map((t) => (
          <Link key={t.key} role="tab" aria-selected={t.key === tab} className={t.key === tab ? s.on : undefined}
            href={`/atletas/${id}?tab=${t.key}`}>{t.label}</Link>
        ))}
      </div>

      <section role="tabpanel" aria-label={TABS.find((t) => t.key === tab)!.label}>
        {tab === 'dados' && (
          <DadosTab athlete={a} priv={privRes.data ?? null} groups={groups} exception={(excRes.data ?? null) as GroupException | null}
            editing={one(sp.editar) === '1' && !anon} saved={one(sp.guardado) === '1'} anonymised={anon} canMove={admin} />
        )}
        {tab === 'assiduidade' && <AssiduidadeTab id={id} all={one(sp.epoca) === 'todas'} groupName={groupName} />}
        {tab === 'biometricos' && <BiometricosTab id={id} />}
        {tab === 'cronometragem' && <CronometragemTab id={id} />}
        {tab === 'testes' && <TestesTab id={id} />}
        {tab === 'performance' && <PerformanceTab id={id} />}
        {tab === 'historico' && admin && <HistoricoTab id={id} groupName={groupName} hideValues={anon} />}
      </section>
    </>
  );
}
