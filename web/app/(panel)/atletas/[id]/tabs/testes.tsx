import { fmtTestValue, type TestUnit } from '@/lib/athlete-format';
import { ptDate, type Segment, segmentLabel } from '@/lib/format';
import { createServerClient } from '@/lib/supabase/server';
import { AvaliacaoDialog, type CatalogTest, EliminarResultado, ResultadoTesteDialog } from '../Resultados';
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
  // The catalogue for "+ Novo resultado": active tests, plus any archived one this athlete already has results on (to correct them).
  const { data: catalogRows } = await sb.from('tests').select('id, name, unit, archived').order('name');
  if (bestRes.error || resultsRes.error || assessRes.error) return <p className="error">Não foi possível carregar os testes.</p>;
  const bests = (bestRes.data ?? []) as Best[];
  const results = (resultsRes.data ?? []) as Result[];
  const assessments = (assessRes.data ?? []) as Assessment[];
  const testIds = [...new Set(results.map((r) => r.test_id))];
  const { data: testRows } = testIds.length ? await sb.from('tests').select('id, name, segment, unit, better').in('id', testIds) : { data: [] };
  const tests = new Map(((testRows ?? []) as T[]).map((t) => [t.id, t]));
  const usedIds = new Set(results.map((r) => r.test_id));
  const allTests = (catalogRows ?? []) as (CatalogTest & { archived: boolean })[];
  const pick = ({ id: tid, name, unit }: CatalogTest) => ({ id: tid, name, unit });
  const activeTests: CatalogTest[] = allTests.filter((t) => !t.archived).map(pick);
  const catalog: CatalogTest[] = allTests.filter((t) => !t.archived || usedIds.has(t.id)).map(pick);
  const sortedBests = [...bests].sort((a, b) => (tests.get(a.test_id)?.name ?? '').localeCompare(tests.get(b.test_id)?.name ?? '', 'pt'));

  return (
    <>
      <div className="row">
        <h2>Melhores marcas</h2>
        <span className="spacer" />
        {activeTests.length ? <ResultadoTesteDialog athleteId={id} tests={activeTests} />
          : <span className="muted">Ainda não há testes no catálogo: crie-os na aplicação.</span>}
      </div>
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
            <thead><tr><th>Data</th><th>Teste</th><th>Resultado</th><th>Notas</th><th aria-label="Ações"></th></tr></thead>
            <tbody>
              {results.map((r) => {
                const t = tests.get(r.test_id);
                return (
                  <tr key={r.id}>
                    <td>{ptDate(r.date)}</td><td>{t?.name ?? '—'}</td><td>{t ? fmtTestValue(r.value, t.unit) : r.value}</td><td>{r.notes ?? '—'}</td>
                    <td><div style={{ display: 'flex', gap: 6 }}>
                      <ResultadoTesteDialog athleteId={id} tests={catalog} existing={r} />
                      <EliminarResultado kind="teste" athleteId={id} id={r.id} label={`${t?.name ?? 'teste'}, ${ptDate(r.date)}`} />
                    </div></td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </>
      )}

      <div className="row">
        <h2>Avaliações do treinador</h2>
        <span className="spacer" />
        <AvaliacaoDialog athleteId={id} />
      </div>
      {assessments.length === 0 ? <p className={s.summary + ' muted'}>Sem avaliações.</p> : (
        <table>
          <thead><tr><th>Data</th><th>Segmento</th><th>Avaliação</th><th>Comentário</th><th aria-label="Ações"></th></tr></thead>
          <tbody>
            {assessments.map((a) => (
              <tr key={a.id}><td>{ptDate(a.date)}</td><td>{segmentLabel(a.segment)}</td><td>{a.score}/5</td><td>{a.comment ?? '—'}</td>
                <td><div style={{ display: 'flex', gap: 6 }}>
                  <AvaliacaoDialog athleteId={id} existing={a} />
                  <EliminarResultado kind="avaliacao" athleteId={id} id={a.id} label={`${segmentLabel(a.segment)}, ${ptDate(a.date)}`} />
                </div></td></tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
