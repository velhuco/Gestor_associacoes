import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound } from 'next/navigation';
import { PerformanceChart } from '@/components/PerformanceChart';
import { fmtRate, summariseAttendance, type AttendanceStatus } from '@/lib/athlete-attendance';
import { athleteName, fmtDecimal, isAnonymised } from '@/lib/athlete-format';
import { getStaffContext } from '@/lib/auth';
import { escalaoFor, type Escalao } from '@/lib/escalao';
import { lisbonToday, ptDate } from '@/lib/format';
import {
  fmtPoint, isMinor, MINOR_WARNING, periodLabel, periodStart, reportFilename, reportTests,
  type ReportKind, type ReportPeriod, type ResultRow, type TestDef,
} from '@/lib/performance';
import { createServerClient } from '@/lib/supabase/server';
import { PrintButton } from './PrintButton';
import s from './relatorio.module.css';

// The athlete report, as in the app: "Simples" (latest result of each test, biometrics, attendance) or
// "Performance" (full history of each test with "Gráficos de performance", biometrics). Saved as PDF by the
// browser's print dialog. Only public columns are read: never athlete_private, medical notes or result notes.

type Params = Record<string, string | string[] | undefined>;
const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? '';
type Athlete = { id: string; first_name: string; last_name: string; date_of_birth: string | null; group_id: string | null };
type M = {
  date: string; weight_kg: number | null; height_cm: number | null; imc: number | null; imc_categoria: string | null;
  indice_cormico: number | null; indice_esquelico: number | null; alavanca: number | null; age_at_phv: number | null;
};
type Mark = { status: AttendanceStatus; sessions: { starts_at: string; cancelled: boolean } | null };

function options(sp: Params) {
  const kind: ReportKind = one(sp.tipo) === 'performance' ? 'performance' : 'simples';
  const period: ReportPeriod = one(sp.periodo) === '12meses' ? '12meses' : 'epoca';
  const biometricsOnly = kind === 'simples' && one(sp.incluir) === 'biometria';
  return { kind, period, biometricsOnly };
}

async function athlete(id: string) {
  const sb = await createServerClient();
  const { data } = await sb.from('athletes').select('id, first_name, last_name, date_of_birth, group_id').eq('id', id).maybeSingle();
  return data as Athlete | null;
}

export async function generateMetadata({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<Params> }): Promise<Metadata> {
  const { id } = await params;
  const { kind } = options(await searchParams);
  const a = /^[0-9a-f-]{36}$/i.test(id) ? await athlete(id) : null;
  // The browser suggests the page title as the PDF's file name.
  if (!a) return { title: 'Relatório' };
  const anon = isAnonymised(a);
  return { title: reportFilename(kind, anon ? 'anonimo' : a.first_name, anon ? '' : a.last_name, lisbonToday()) };
}

export default async function RelatorioPage({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<Params> }) {
  const { id } = await params;
  if (!/^[0-9a-f-]{36}$/i.test(id)) notFound();
  const { kind, period, biometricsOnly } = options(await searchParams);
  const performance = kind === 'performance';
  const today = lisbonToday();
  const ctx = await getStaffContext();
  const sb = await createServerClient();
  const [a, groupsRes, escRes, mRes, rRes, attRes] = await Promise.all([
    athlete(id),
    sb.from('groups').select('id, name'),
    sb.from('escaloes').select('name, ages'),
    sb.from('v_body_measurements')
      .select('date, weight_kg, height_cm, imc, imc_categoria, indice_cormico, indice_esquelico, alavanca, age_at_phv')
      .eq('athlete_id', id).order('date', { ascending: false }).limit(1),
    sb.from('test_results').select('test_id, date, value').eq('athlete_id', id),
    sb.from('attendance').select('status, sessions(starts_at, cancelled)').eq('athlete_id', id),
  ]);
  if (!a) notFound();
  if (mRes.error || rRes.error || attRes.error) return <p className="error">Não foi possível preparar o relatório. Recarregue a página.</p>;

  const results = (rRes.data ?? []) as ResultRow[];
  const ids = [...new Set(results.map((r) => r.test_id))];
  const { data: testRows } = ids.length ? await sb.from('tests').select('id, name, segment, unit, better').in('id', ids) : { data: [] };
  const tests = reportTests(kind, period, today, results, (testRows ?? []) as TestDef[]);
  const charted = tests.filter((h) => h.points.length > 1);

  const group = (groupsRes.data ?? []).find((g) => g.id === a.group_id)?.name;
  const escalao = escalaoFor(a.date_of_birth, Number(today.slice(0, 4)), (escRes.data ?? []) as Escalao[]);
  const subtitle = [a.date_of_birth?.slice(0, 4), group, escalao].filter(Boolean).join(' · ');
  const m = ((mRes.data ?? []) as M[])[0];
  const from = periodStart(period, today);
  const marks = ((attRes.data ?? []) as unknown as Mark[])
    .filter((x) => x.sessions && !x.sessions.cancelled)
    .filter((x) => { const d = lisbonToday(new Date(x.sessions!.starts_at)); return d >= from && d <= today; });
  const att = summariseAttendance(marks);
  const title = performance ? 'Relatório de performance' : 'Relatório individual';

  const q = (o: Partial<{ tipo: ReportKind; periodo: ReportPeriod; incluir: string }>) => {
    const p = new URLSearchParams({ tipo: kind, periodo: period, incluir: biometricsOnly ? 'biometria' : 'tudo', ...o });
    return `/atletas/${id}/relatorio?${p}`;
  };
  const chip = (on: boolean, href: string, label: string) => (
    <Link className={on ? 'chip on' : 'chip'} href={href} aria-current={on ? 'true' : undefined}>{label}</Link>
  );

  return (
    <>
      <div className={s.toolbar}>
        <p className="muted"><Link href={`/atletas/${id}?tab=performance`}>{athleteName(a)}</Link> › Exportar PDF</p>
        <div className={s.choice}>
          <span>Tipo</span>
          {chip(!performance, q({ tipo: 'simples' }), 'Simples')}
          {chip(performance, q({ tipo: 'performance' }), 'Performance')}
          <span className="muted">
            {performance ? 'Histórico completo de cada teste com gráficos de performance, e dados biométricos.'
              : 'Último resultado de cada teste, dados biométricos e assiduidade.'}
          </span>
        </div>
        {!performance && (
          <>
            <div className={s.choice}>
              <span>Período</span>
              {chip(period === 'epoca', q({ periodo: 'epoca' }), `Época ${today.slice(0, 4)}`)}
              {chip(period === '12meses', q({ periodo: '12meses' }), 'Últimos 12 meses')}
            </div>
            <div className={s.choice}>
              <span>Incluir</span>
              {chip(!biometricsOnly, q({ incluir: 'tudo' }), 'Tudo')}
              {chip(biometricsOnly, q({ incluir: 'biometria' }), 'Só biometria')}
            </div>
          </>
        )}
        <div className="row">
          <PrintButton />
          <span className="muted">Sem dados privados (NIF, morada, emails) nem notas médicas no relatório.</span>
        </div>
      </div>

      <article className={s.sheet} data-testid="report">
        <h1 className={s.club}>{ctx.clubName}</h1>
        <div className="muted">{title} · {ptDate(today)}</div>
        <h2 className={s.name} style={{ border: 0, color: 'inherit', fontSize: 22 }}>{athleteName(a)}</h2>
        {subtitle && <div className="muted">{subtitle}</div>}
        {!biometricsOnly && <div className="muted">Período: {periodLabel(kind, period, today, ptDate)}</div>}

        <h2>{m ? `Dados biométricos (${ptDate(m.date)})` : 'Dados biométricos'}</h2>
        {!m ? <p className="muted">Sem medições.</p> : (
          <dl className={s.rows}>
            <dt>Peso / Altura</dt><dd>{fmtDecimal(m.weight_kg)} kg / {fmtDecimal(m.height_cm)} cm</dd>
            {m.imc !== null && <><dt>IMC</dt><dd>{fmtDecimal(m.imc)}{m.imc_categoria ? ` · ${m.imc_categoria} (OMS)` : ''}</dd></>}
            {(m.indice_cormico !== null || m.indice_esquelico !== null) && (
              <><dt>Í. córmico / esquélico</dt><dd>{fmtDecimal(m.indice_cormico)} / {fmtDecimal(m.indice_esquelico)}</dd></>
            )}
            {m.alavanca !== null && <><dt>Alavanca</dt><dd>{fmtDecimal(m.alavanca, Math.abs(Number(m.alavanca)) < 10 ? 2 : 1)}</dd></>}
            {m.age_at_phv !== null && <><dt>Idade no PHV (est.)</dt><dd>{fmtDecimal(m.age_at_phv)} anos</dd></>}
          </dl>
        )}

        {!biometricsOnly && !performance && (
          <>
            <h2>Testes</h2>
            {!tests.length ? <p className="muted">Sem testes no período.</p> : (
              <dl className={s.rows}>
                {tests.flatMap((h) => [
                  <dt key={`n${h.test.id}`}>{h.test.name}</dt>,
                  <dd key={`v${h.test.id}`}>último {fmtPoint(h, h.latest)} ({ptDate(h.latest.date)})</dd>,
                ])}
              </dl>
            )}
            <h2>Assiduidade</h2>
            {att.rate === null ? <p className="muted">Sem registos de presença no período.</p> : (
              <dl className={s.rows}>
                <dt>{fmtRate(att.rate)} de presença</dt>
                <dd>{att.race} {att.race === 1 ? 'prova' : 'provas'} · {att.total} {att.total === 1 ? 'treino marcado' : 'treinos marcados'}</dd>
                <dt>Presente {att.present} · Falta {att.absent} · Justificada {att.excused} · Prova {att.race}</dt><dd />
              </dl>
            )}
          </>
        )}

        {performance && (
          <>
            <h2>Histórico de testes</h2>
            {!tests.length ? <p className="muted">Sem resultados de testes.</p> : (
              <dl className={s.rows}>
                {tests.flatMap((h) => [
                  <dt key={`n${h.test.id}`}>{h.test.name}</dt>,
                  <dd key={`b${h.test.id}`}>melhor {fmtPoint(h, h.best)} ({ptDate(h.best.date)})</dd>,
                  ...[...h.points].reverse().flatMap((p, i) => [
                    <dt key={`d${h.test.id}${i}`} className={s.sub}>{ptDate(p.date)}</dt>,
                    <dd key={`v${h.test.id}${i}`}>{fmtPoint(h, p)}</dd>,
                  ]),
                ])}
              </dl>
            )}
            {charted.length > 0 && (
              <>
                <h2>Gráficos de performance</h2>
                {charted.map((h) => (
                  <div key={h.test.id} className={s.chart}>
                    <div className={s.chartHead}><b>{h.test.name}</b><span className="muted">último {fmtPoint(h, h.latest)} · melhor {fmtPoint(h, h.best)}</span></div>
                    <PerformanceChart h={h} />
                  </div>
                ))}
              </>
            )}
          </>
        )}

        {isMinor(a.date_of_birth, today) && <div className={s.warn}>{MINOR_WARNING}</div>}
        <div className={s.foot}>Gestor de Atletas</div>
      </article>
    </>
  );
}
