import Link from 'next/link';
import { PerformanceChart } from '@/components/PerformanceChart';
import { ptDate } from '@/lib/format';
import { fmtPoint, testHistories, type ResultRow, type TestDef } from '@/lib/performance';
import { createServerClient } from '@/lib/supabase/server';
import s from '../page.module.css';

/** "Performance" tab: "Gráficos de performance" (one chart per test with two or more results) and the PDF export. */
export async function PerformanceTab({ id }: { id: string }) {
  const sb = await createServerClient();
  const { data, error } = await sb.from('test_results').select('test_id, date, value').eq('athlete_id', id);
  if (error) return <p className="error">Não foi possível carregar os gráficos.</p>;
  const results = (data ?? []) as ResultRow[];
  const ids = [...new Set(results.map((r) => r.test_id))];
  const { data: testRows } = ids.length ? await sb.from('tests').select('id, name, segment, unit, better').in('id', ids) : { data: [] };
  const charted = testHistories(results, (testRows ?? []) as TestDef[]).filter((h) => h.points.length > 1);

  return (
    <>
      <div className="row" style={{ marginBottom: 8 }}>
        <h2 style={{ margin: 0 }}>Gráficos de performance</h2>
        <span className="spacer" />
        <Link className="btn primary" href={`/atletas/${id}/relatorio`}>Exportar PDF</Link>
      </div>
      {charted.length === 0 ? <p className="muted">Sem gráficos: cada teste precisa de pelo menos dois resultados.</p> : (
        <div className={s.charts}>
          {charted.map((h) => (
            <div key={h.test.id} className={s.chartCard}>
              <b>{h.test.name}</b>
              <div className="muted">
                {ptDate(h.points[0].date)} a {ptDate(h.latest.date)} · {h.points.length} resultados · {h.test.better === 'lower' ? 'menor é melhor' : 'maior é melhor'}
              </div>
              <PerformanceChart h={h} />
              <div className="muted">Melhor {fmtPoint(h, h.best)} ({ptDate(h.best.date)})</div>
            </div>
          ))}
        </div>
      )}
    </>
  );
}
