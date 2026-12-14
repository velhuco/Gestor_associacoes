'use client';

import { useRouter } from 'next/navigation';
import { useState, useTransition } from 'react';
import { moveAthlete } from '../actions';
import { Dialog } from '../_components/Dialog';
import ui from '../_components/atletas.module.css';

/** Moves an athlete to another group. For a member-only athlete (no group) it puts them in a group, and so in the school. */
export function MoveButton({ id, currentGroupId, groups }: { id: string; currentGroupId: string | null; groups: { id: string; name: string }[] }) {
  const joining = currentGroupId === null;
  const label = joining ? 'Pôr num grupo…' : 'Mudar de grupo…';
  const [open, setOpen] = useState(false);
  const [group, setGroup] = useState('');
  const [reason, setReason] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const router = useRouter();
  const close = () => { setOpen(false); setGroup(''); setReason(''); setError(null); };

  return (
    <>
      <button type="button" className={`${ui.btn} ${ui.small}`} onClick={() => setOpen(true)}>{label}</button>
      <Dialog open={open} title={joining ? 'Pôr num grupo' : 'Mudar de grupo'} onClose={close}>
        {joining && <p className="muted">Ao entrar num grupo passa a atleta da escola. Continua sócio.</p>}
        <form className={ui.form} onSubmit={(e) => {
          e.preventDefault();
          start(async () => {
            const r = await moveAthlete(id, group, reason);
            if (r.ok) { close(); router.refresh(); } else setError(r.error);
          });
        }}>
          <label>Novo grupo
            <select value={group} onChange={(e) => setGroup(e.target.value)} required>
              <option value="">Escolha o grupo</option>
              {groups.filter((g) => g.id !== currentGroupId).map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
            </select>
          </label>
          <label>Motivo
            <textarea rows={3} value={reason} onChange={(e) => setReason(e.target.value)} required placeholder="Fica no registo de alterações" />
          </label>
          {error && <p className="error" role="alert">{error}</p>}
          <div className={ui.actions}>
            <button type="button" className={ui.btn} onClick={close}>Cancelar</button>
            <button type="submit" className={`${ui.btn} ${ui.primary}`} disabled={pending || !group || !reason.trim()}>{joining ? 'Guardar' : 'Mudar'}</button>
          </div>
        </form>
      </Dialog>
    </>
  );
}
