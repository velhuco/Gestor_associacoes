'use client';
import Link from 'next/link';
import { useEffect, useId, useRef, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { segmentLabel } from '@/lib/format';
import { SEGMENT_KEYS, WEEKDAYS } from '@/lib/slots';
import { saveSlotForm, toggleSlotForm } from '../actions';
import s from '../page.module.css';
import { Result } from './Result';
import { useFormAction } from './useFormAction';

export type SlotValues = {
  id: string; weekday: number; start: string; end: string; segment: string; location: string;
  valid_from: string; valid_to: string; active: boolean;
};

type Props = { groups: { id: string; name: string }[]; groupId: string; groupName: string; slot?: SlotValues };

export function SlotForm({ groups, groupId, groupName, slot }: Props) {
  const id = useId();
  const form = useRef<HTMLFormElement>(null);
  const save = useFormAction(saveSlotForm);
  const toggle = useFormAction(toggleSlotForm);
  const [last, setLast] = useState<'save' | 'toggle'>('save');
  const state = last === 'save' ? save.state : toggle.state;

  // A new slot saved: clear the form for the next one.
  useEffect(() => {
    if (!slot && save.state?.ok) form.current?.reset();
  }, [save.state, slot]);

  const f = (k: string) => `${id}-${k}`;
  const toggleTo = (active: boolean) => {
    const fd = new FormData();
    fd.set('id', slot!.id);
    fd.set('active', String(active));
    setLast('toggle');
    toggle.runWith(fd);
  };

  return (
    <Card id="slot" className={s.form}>
      <h2>{slot ? 'Treino semanal' : 'Novo treino semanal'} · {groupName}</h2>
      {slot && !slot.active && <p className="chip warn">Desativado: não gera treinos.</p>}
      <form ref={form} onSubmit={(e) => { setLast('save'); save.submit(e); }} noValidate>
        {slot && <input type="hidden" name="id" value={slot.id} />}
        <label htmlFor={f('group')}>Grupo</label>
        <select id={f('group')} name="group_id" defaultValue={groupId}>
          {groups.map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
        </select>
        <div className={s.two}>
          <div>
            <label htmlFor={f('weekday')}>Dia</label>
            <select id={f('weekday')} name="weekday" defaultValue={slot?.weekday ?? 1}>
              {WEEKDAYS.map((w, i) => <option key={w} value={i + 1}>{w}</option>)}
            </select>
          </div>
          <div>
            <label htmlFor={f('segment')}>Segmento</label>
            <select id={f('segment')} name="segment" defaultValue={slot?.segment ?? 'natacao'}>
              {SEGMENT_KEYS.map((k) => <option key={k} value={k}>{segmentLabel(k)}</option>)}
            </select>
          </div>
          <div>
            <label htmlFor={f('start')}>Início</label>
            <input id={f('start')} name="start" type="time" defaultValue={slot?.start} required />
          </div>
          <div>
            <label htmlFor={f('end')}>Fim</label>
            <input id={f('end')} name="end" type="time" defaultValue={slot?.end} required />
          </div>
        </div>
        <label htmlFor={f('location')}>Local</label>
        <input id={f('location')} name="location" defaultValue={slot?.location} />
        <div className={s.two}>
          <div>
            <label htmlFor={f('from')}>Válido desde</label>
            <input id={f('from')} name="valid_from" type="date" defaultValue={slot?.valid_from} />
          </div>
          <div>
            <label htmlFor={f('to')}>Válido até (opcional)</label>
            <input id={f('to')} name="valid_to" type="date" defaultValue={slot?.valid_to} />
          </div>
        </div>
        <Result state={state} />
        <p className={`row ${s.actions}`}>
          <Button variant="primary" type="submit" disabled={save.pending}>Guardar</Button>
          {slot && (slot.active
            ? <Button type="button" disabled={toggle.pending} onClick={() => toggleTo(false)}>Desativar</Button>
            : <Button type="button" disabled={toggle.pending} onClick={() => toggleTo(true)}>Reativar</Button>)}
          {slot && <Link className="btn" href={`/horario?grupo=${groupId}#slot`}>Novo</Link>}
          <span className="spacer" />
          <span className="muted">Mudar o horário não apaga treinos passados.</span>
        </p>
      </form>
    </Card>
  );
}
