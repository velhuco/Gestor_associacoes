'use client';

import { useState, useTransition } from 'react';
import { revealMedicalNotes } from '../actions';
import ui from '../_components/atletas.module.css';

/** Medical notes stay hidden until asked for; each opening is written to the change log. */
export function MedicalNotes({ id }: { id: string }) {
  const [state, setState] = useState<{ notes: string | null } | { error: string } | null>(null);
  const [pending, start] = useTransition();
  if (state && 'notes' in state) return <span style={{ whiteSpace: 'pre-wrap' }}>{state.notes || 'Sem notas médicas'}</span>;
  return (
    <span>
      <button type="button" className={`${ui.btn} ${ui.small}`} disabled={pending}
        onClick={() => start(async () => {
          const r = await revealMedicalNotes(id);
          setState(r.ok ? { notes: r.notes } : { error: r.error });
        })}>
        Ver notas médicas
      </button>
      {state && 'error' in state && <span className="error" role="alert">{state.error}</span>}
    </span>
  );
}
