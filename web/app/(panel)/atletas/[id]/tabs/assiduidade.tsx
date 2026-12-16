import Link from 'next/link';
import {
  ATTENDANCE_CODE, ATTENDANCE_LABEL, type AttendanceStatus, currentSeason, fmtRate, type Season, summariseAttendance,
} from '@/lib/athlete-attendance';
import { lisbonToday, ptDate, ptTime, type Segment, segmentLabel } from '@/lib/format';
import { createServerClient } from '@/lib/supabase/server';
import s from '../page.module.css';

type Mark = { status: AttendanceStatus; sessions: { starts_at: string; segment: Segment | null; group_id: string; cancelled: boolean } | null };

const plural = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`;

export async function AssiduidadeTab({ id, all, groupName }: { id: string; all: boolean; groupName: Map<string, string> }) {
  const sb = await createServerClient();
  const [marksRes, seasonsRes] = await Promise.all([
    sb.from('attendance').select('status, sessions(starts_at, segment, group_id, cancelled)').eq('athlete_id', id),
    sb.from('seasons').select('name, change_date'),
  ]);
  if (marksRes.error) return <p className="error">Não foi possível carregar a assiduidade.</p>;
  const season = currentSeason((seasonsRes.data ?? []) as Season[], lisbonToday());
  const marks = ((marksRes.data ?? []) as unknown as Mark[])
    .filter((m) => m.sessions && !m.sessions.cancelled)
    .map((m) => ({ ...m, day: lisbonToday(new Date(m.sessions!.starts_at)) }))
    .filter((m) => all || !season || (m.day >= season.from && (!season.to || m.day < season.to)))
    .sort((a, b) => b.sessions!.starts_at.localeCompare(a.sessions!.starts_at));
  const sum = summariseAttendance(marks);
  const scope = all || !season ? 'Desde sempre' : `Época ${season.name}`;

  return (
    <>
      <p className={s.summary} data-testid="attendance-summary">
        {scope}: <b>{fmtRate(sum.rate)} presente</b> · {plural(sum.absent, 'falta', 'faltas')} · {plural(sum.excused, 'justificada', 'justificadas')} · {plural(sum.race, 'prova', 'provas')}
        {' '}<span className="muted">({plural(sum.total, 'treino marcado', 'treinos marcados')}; presenças e provas contam como presente)</span>
      </p>
      {season && (
        <p className="muted">
          {all ? <Link href={`/atletas/${id}?tab=assiduidade`}>Só a época {season.name}</Link>
            : <Link href={`/atletas/${id}?tab=assiduidade&epoca=todas`}>Ver desde sempre</Link>}
        </p>
      )}
      {marks.length === 0 ? <p className="muted">Sem registos de presença.</p> : (
        <table>
          <thead><tr><th>Data</th><th>Hora</th><th>Grupo</th><th>Segmento</th><th>Estado</th></tr></thead>
          <tbody>
            {marks.map((m, i) => (
              <tr key={i}>
                <td>{ptDate(m.day)}</td>
                <td>{ptTime(m.sessions!.starts_at)}</td>
                <td>{groupName.get(m.sessions!.group_id) ?? '—'}</td>
                <td>{m.sessions!.segment ? segmentLabel(m.sessions!.segment) : '—'}</td>
                <td><span className={`${s.code} ${s[m.status]}`}>{ATTENDANCE_CODE[m.status]}</span> {ATTENDANCE_LABEL[m.status]}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
