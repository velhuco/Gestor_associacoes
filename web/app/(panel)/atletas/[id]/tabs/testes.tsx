import { fmtTestValue, type TestUnit } from '@/lib/athlete-format';
import { ptDate, type Segment, segmentLabel } from '@/lib/format';
import { createServerClient } from '@/lib/supabase/server';
import s from '../page.module.css';

type T = { id: string; name: string; segment: Segment; unit: TestUnit; better: 'lower' | 'higher' };
type Best = { test_id: string; best_value: number; best_date: string; latest_value: number; latest_date: string; result_count: number };
type Result = { id: string; test_id: string; date: string; value: number; notes: string | null };
type Assessment = { id: string; date: string; segment: Segment; score: number; comment: string | null };

export async function TestesTab({ id }: { id: string }) {
  const sb = await createServerClient();
  const [bestRes, resultsRes, assessRes] = await Promise.all([
    sb.from('v_test_bests').select('test_id, best_value, best_date, latest_value, latest_date, result_count').eq('athlete_id', id),
    sb.from('test_results').select('id, test_id, date, value, notes').eq('athlete_id', id).order('date', { ascending: false }),
    sb.from('assessments').select('id, date, segment, score, comment').eq('athlete_id', id).order('date', { ascending: false }),
  ]);
  if (bestRes.error || resultsRes.error || assessRes.error) return <p className="error">Não foi possível carregar os testes.</p>;
  const bests = (bestRes.data ?? []) as Best[];
  const results = (resultsRes.data ?? []) as Result[];
  const assessments = (assessRes.data ?? []) as Assessment[];
  const testIds = [...new Set(results.map((r) => r.test_id))];
  const { data: testRows } = testIds.length ? await sb.from('tests').select('id, name, segment, unit, better').in('id', testIds) : { data: [] };
  const tests = new Map(((testRows ?? []) as T[]).map((t) => [t.id, t]));
  const sortedBests = [...bests].sort((a, b) => (tests.get(a.test_id)?.name ?? '').localeCompare(tests.get(b.test_id)?.name ?? '', 'pt'));

  return (
    <>
      <h2>Melhores marcas</h2>
      {sortedBests.length === 0 ? <p className="muted">Sem resultados de testes.</p> : (
        <table data-testid="test-bests">
          <thead><tr><th>Teste</th><th>Segmento</th><th>Último</th><th>Melhor</th><th>Data</th><th>Resultados</th></tr></thead>
          <tbody>
            {sortedBests.map((b) => {
              const t = tests.get(b.test_id);
              if (!t) return null;
              return (
                <tr key={b.test_id}>
                  <td>{t.name}</td><td>{segmentLabel(t.segment)}</td><td>{fmtTestValue(b.latest_value, t.unit)}</td>
                  <td><b>{fmtTestValue(b.best_value, t.unit)}</b> <span className="muted">({ptDate(b.best_date)})</span></td>
                  <td>{ptDate(b.latest_date)}</td><td>{b.result_count}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      )}

      {results.length > 0 && (
        <>
          <h2>Todos os resultados</h2>
          <table>
            <thead><tr><th>Data</th><th>Teste</th><th>Resultado</th><th>Notas</th></tr></thead>
            <tbody>
              {results.map((r) => {
                const t = tests.get(r.test_id);
                return (
                  <tr key={r.id}>
                    <td>{ptDate(r.date)}</td><td>{t?.name ?? '—'}</td><td>{t ? fmtTestValue(r.value, t.unit) : r.value}</td><td>{r.notes ?? '—'}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </>
      )}

      <h2>Avaliações do treinador</h2>
      {assessments.length === 0 ? <p className={s.summary + ' muted'}>Sem avaliações.</p> : (
        <table>
          <thead><tr><th>Data</th><th>Segmento</th><th>Avaliação</th><th>Comentário</th></tr></thead>
          <tbody>
            {assessments.map((a) => (
              <tr key={a.id}><td>{ptDate(a.date)}</td><td>{segmentLabel(a.segment)}</td><td>{a.score}/5</td><td>{a.comment ?? '—'}</td></tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
