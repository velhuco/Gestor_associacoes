'use client';
import { useEffect, useId, useRef, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { segmentLabel } from '@/lib/format';
import { SEGMENT_KEYS } from '@/lib/slots';
import { addExtraSessionForm } from '../actions';
import s from '../page.module.css';
import { Result } from './Result';
import { useFormAction } from './useFormAction';

export function ExtraSession({ groupId, today }: { groupId: string; today: string }) {
  const [open, setOpen] = useState(false);
  const { state, submit, pending } = useFormAction(addExtraSessionForm);
  const form = useRef<HTMLFormElement>(null);
  const id = useId();
  const f = (k: string) => `${id}-${k}`;

  useEffect(() => {
    if (state?.ok) form.current?.reset();
  }, [state]);

  if (!open) {
    return (
      <p className="row" style={{ marginTop: 10 }}>
        <Button small type="button" onClick={() => setOpen(true)}>+ Treino extra (fora do horário)</Button>
      </p>
    );
  }
  return (
    <form id="extra" ref={form} className={s.form} onSubmit={submit} noValidate>
      <h2 style={{ marginTop: 16 }}>Treino extra</h2>
      <input type="hidden" name="group_id" value={groupId} />
      <div className={s.two}>
        <div><label htmlFor={f('date')}>Data</label><input id={f('date')} name="date" type="date" defaultValue={today} required /></div>
        <div>
          <label htmlFor={f('segment')}>Segmento</label>
          <select id={f('segment')} name="segment" defaultValue="natacao">
            {SEGMENT_KEYS.map((k) => <option key={k} value={k}>{segmentLabel(k)}</option>)}
          </select>
        </div>
        <div><label htmlFor={f('start')}>Início</label><input id={f('start')} name="start" type="time" required /></div>
        <div><label htmlFor={f('end')}>Fim</label><input id={f('end')} name="end" type="time" required /></div>
      </div>
      <label htmlFor={f('location')}>Local</label>
      <input id={f('location')} name="location" />
      <label htmlFor={f('notes')}>Notas (opcional)</label>
      <input id={f('notes')} name="notes" />
      <Result state={state} />
      <p className={`row ${s.actions}`}>
        <Button variant="primary" type="submit" disabled={pending}>Criar treino extra</Button>
        <Button type="button" onClick={() => setOpen(false)}>Fechar</Button>
      </p>
    </form>
  );
}
