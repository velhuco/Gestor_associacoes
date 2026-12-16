import Link from 'next/link';
import { Card } from '@/components/ui/Card';
import { lisbonToday, ptTime, segmentLabel, type Segment } from '@/lib/format';
import { addDays, addMinutes, lisbonToUtc, weekdayShort, WEEKDAYS_SHORT } from '@/lib/slots';
import { createServerClient } from '@/lib/supabase/server';
import { CancelSession } from './components/CancelSession';
import { ExtraSession } from './components/ExtraSession';
import { GenerateForm } from './components/GenerateForm';
import { SlotForm, type SlotValues } from './components/SlotForm';
import s from './page.module.css';

type Slot = {
  id: string; group_id: string; weekday: number; start_time: string; duration_minutes: number;
  segment: Segment | null; location: string | null; active: boolean; valid_from: string | null; valid_to: string | null;
};
type Session = {
  id: string; starts_at: string; segment: Segment | null; location: string | null; notes: string | null;
  cancelled: boolean; slot_id: string | null;
};

const SEG_CLASS: Record<Segment, string> = { natacao: s.nat, ciclismo: s.cic, corrida: s.cor, transicoes: s.tra, outro: s.out };
const UPCOMING_DAYS = 14;

function one(v: string | string[] | undefined): string {
  return (Array.isArray(v) ? v[0] : v) ?? '';
}

export default async function HorarioPage({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const sp = await searchParams;
  const today = lisbonToday();
  const sb = await createServerClient();
  const [groupsRes, slotsRes] = await Promise.all([
    sb.from('groups').select('id, name').eq('active', true).order('sort_order').order('name'),
    sb.from('training_slots')
      .select('id, group_id, weekday, start_time, duration_minutes, segment, location, active, valid_from, valid_to')
      .order('start_time'),
  ]);
  const groups = groupsRes.data ?? [];
  const slots = (slotsRes.data ?? []) as Slot[];
  const group = groups.find((g) => g.id === one(sp.grupo)) ?? groups[0];
  const editing = slots.find((x) => x.id === one(sp.slot) && x.group_id === group?.id);

  const sessionsRes = group
    ? await sb.from('sessions').select('id, starts_at, segment, location, notes, cancelled, slot_id')
      .eq('group_id', group.id)
      .gte('starts_at', lisbonToUtc(today, '00:00'))
      .lt('starts_at', lisbonToUtc(addDays(today, UPCOMING_DAYS + 1), '00:00'))
      .order('starts_at')
    : null;
  const sessions = (sessionsRes?.data ?? []) as Session[];
  const failed = [groupsRes, slotsRes, sessionsRes].some((r) => r?.error);

  const byCell = new Map<string, Slot[]>();
  for (const x of slots) {
    const k = `${x.group_id}:${x.weekday}`;
    byCell.set(k, [...(byCell.get(k) ?? []), x]);
  }
  const slotValues: SlotValues | undefined = editing && {
    id: editing.id, weekday: editing.weekday, start: editing.start_time.slice(0, 5),
    end: addMinutes(editing.start_time, editing.duration_minutes), segment: editing.segment ?? 'outro',
    location: editing.location ?? '', valid_from: editing.valid_from ?? '', valid_to: editing.valid_to ?? '', active: editing.active,
  };

  return (
    <>
      <div className="row">
        <h1 style={{ margin: 0 }}>Horário dos treinos</h1>
        <span className="spacer" />
        <GenerateForm from={today} to={addDays(today, UPCOMING_DAYS)} />
        {group && <Link className="btn primary" href={`/horario?grupo=${group.id}#slot`}>+ Novo treino semanal</Link>}
      </div>
      <p className="muted">
        Os treinos de cada semana são criados automaticamente a partir deste horário, com duas semanas de antecedência.
        O treinador abre as presenças num treino já pronto.
      </p>
      {failed && <p className="error">Não foi possível carregar o horário. Recarregue a página.</p>}

      <div className={s.legend}>
        {(['natacao', 'ciclismo', 'corrida'] as Segment[]).map((k) => (
          <span key={k} className={`${s.sg} ${SEG_CLASS[k]}`}>{segmentLabel(k)}</span>
        ))}
      </div>
      <Card>
        <table className={s.week} aria-label="Horário semanal">
          <thead>
            <tr><th />{WEEKDAYS_SHORT.map((d) => <th key={d} scope="col">{d}</th>)}</tr>
          </thead>
          <tbody>
            {groups.map((g) => (
              <tr key={g.id} className={g.id === group?.id ? s.selected : undefined}>
                <th scope="row"><Link href={`/horario?grupo=${g.id}`}>{g.name}</Link></th>
                {WEEKDAYS_SHORT.map((d, i) => (
                  <td key={d} data-day={d}>
                    {(byCell.get(`${g.id}:${i + 1}`) ?? []).map((x) => (
                      <Link
                        key={x.id}
                        href={`/horario?grupo=${g.id}&slot=${x.id}#slot`}
                        data-testid="slot"
                        data-segment={x.segment ?? 'outro'}
                        data-active={String(x.active)}
                        title={x.active ? 'Editar' : 'Desativado'}
                        className={[s.sg, SEG_CLASS[x.segment ?? 'outro'], !x.active && s.off, x.id === editing?.id && s.editing].filter(Boolean).join(' ')}
                      >
                        <b>{x.start_time.slice(0, 5)}–{addMinutes(x.start_time, x.duration_minutes)}</b>
                        {x.segment ? segmentLabel(x.segment) : 'Treino'}
                        {x.location && <><br /><span className="muted">{x.location}</span></>}
                      </Link>
                    ))}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
        {groups.length === 0 && <p className="muted">Não há grupos ativos. Crie-os em Treinadores e grupos.</p>}
      </Card>

      {group && (
        <div className={s.panels}>
          <SlotForm
            key={editing?.id ?? `novo-${group.id}`}
            groups={groups}
            groupId={group.id}
            groupName={group.name}
            slot={slotValues}
          />
          <Card className="card-table">
            <h2>Próximos treinos · {group.name}</h2>
            {sessions.length === 0 ? (
              <p className="muted">Sem treinos nos próximos {UPCOMING_DAYS} dias.</p>
            ) : (
              <table aria-label="Próximos treinos">
                <thead><tr><th>Dia</th><th>Treino</th><th>Local</th><th /></tr></thead>
                <tbody>
                  {sessions.map((x) => (
                    <tr key={x.id}>
                      <td>{weekdayShort(x.starts_at)}</td>
                      <td>
                        {ptTime(x.starts_at)} {x.segment ? segmentLabel(x.segment) : 'Treino'}
                        {!x.slot_id && <> <span className="chip">Extra</span></>}
                      </td>
                      <td>{x.location ?? '—'}</td>
                      <td>
                        {x.cancelled ? (
                          <>
                            <span className="chip err">Cancelado</span>
                            {x.notes && <span className={`muted ${s.reason}`}>{x.notes}</span>}
                          </>
                        ) : <CancelSession id={x.id} />}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
            <ExtraSession groupId={group.id} today={today} />
            <p className={s.note}>
              Um treino cancelado não volta a ser criado e não conta como falta para ninguém.
              Férias (Natal, Páscoa): por agora cancelam-se os treinos um a um.
            </p>
          </Card>
        </div>
      )}
    </>
  );
}
