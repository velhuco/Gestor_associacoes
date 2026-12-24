import { fmtPositions, fmtSeconds } from '@/lib/athlete-format';
import { ptDate } from '@/lib/format';
import { createServerClient } from '@/lib/supabase/server';
import { EliminarResultado, ProvaDialog } from '../Resultados';
import s from '../page.module.css';

type R = {
  id: string; date: string; event_name: string; distance: string | null; category: string | null; overall_seconds: number | null;
  swim_seconds: number | null; t1_seconds: number | null; bike_seconds: number | null; t2_seconds: number | null; run_seconds: number | null;
  position_overall: number | null; position_category: number | null; notes: string | null;
};

export async function CronometragemTab({ id }: { id: string }) {
  const sb = await createServerClient();
  const { data, error } = await sb.from('race_results').select('*').eq('athlete_id', id).order('date', { ascending: false });
  if (error) return <p className="error">Não foi possível carregar as provas.</p>;
  const rows = (data ?? []) as R[];
  const add = <div className="row"><span className="spacer" /><ProvaDialog athleteId={id} /></div>;
  if (!rows.length) return <>{add}<p className="muted">Sem provas registadas.</p></>;
  return (
    <>
    {add}
    <div className={s.tableWrap}>
      <table>
        <thead>
          <tr><th>Data</th><th>Prova</th><th>Distância</th><th>Escalão</th><th>Tempo</th><th>Natação</th><th>T1</th><th>Ciclismo</th><th>T2</th><th>Corrida</th><th>Class.</th><th aria-label="Ações"></th></tr>
        </thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.id} title={r.notes ?? undefined}>
              <td>{ptDate(r.date)}</td><td>{r.event_name}</td><td>{r.distance ?? '—'}</td><td>{r.category ?? '—'}</td>
              <td><b>{fmtSeconds(r.overall_seconds)}</b></td><td>{fmtSeconds(r.swim_seconds)}</td><td>{fmtSeconds(r.t1_seconds)}</td>
              <td>{fmtSeconds(r.bike_seconds)}</td><td>{fmtSeconds(r.t2_seconds)}</td><td>{fmtSeconds(r.run_seconds)}</td>
              <td>{fmtPositions(r.position_overall, r.position_category)}</td>
              <td><div style={{ display: 'flex', gap: 6 }}>
                <ProvaDialog athleteId={id} existing={r} />
                <EliminarResultado kind="prova" athleteId={id} id={r.id} label={`${r.event_name}, ${ptDate(r.date)}`} />
              </div></td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
    </>
  );
}
