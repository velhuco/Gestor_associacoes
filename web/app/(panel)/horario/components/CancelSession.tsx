'use client';
import { useId, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { cancelSessionForm } from '../actions';
import s from '../page.module.css';
import { Result } from './Result';
import { useFormAction } from './useFormAction';

export function CancelSession({ id }: { id: string }) {
  const [open, setOpen] = useState(false);
  const { state, submit, pending } = useFormAction(cancelSessionForm);
  const reasonId = useId();
  if (!open) return <Button small type="button" onClick={() => setOpen(true)}>Cancelar</Button>;
  return (
    <form className={s.cancelForm} onSubmit={submit}>
      <input type="hidden" name="id" value={id} />
      <label className="muted" htmlFor={reasonId}>Motivo</label>
      <input id={reasonId} name="reason" placeholder="Piscina fechada, prova…" autoFocus />
      <Button small variant="primary" type="submit" disabled={pending}>Confirmar</Button>
      <Button small type="button" onClick={() => setOpen(false)}>Voltar</Button>
      {state && !state.ok && <Result state={state} />}
    </form>
  );
}
