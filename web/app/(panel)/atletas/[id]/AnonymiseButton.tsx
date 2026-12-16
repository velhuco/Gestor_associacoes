'use client';

import { useRouter } from 'next/navigation';
import { useState, useTransition } from 'react';
import { anonymiseAthlete } from '../actions';
import { Dialog } from '../_components/Dialog';
import ui from '../_components/atletas.module.css';

/** GDPR erasure: irreversible, so the admin types the athlete's exact full name before the button unlocks. */
export function AnonymiseButton({ id, fullName }: { id: string; fullName: string }) {
  const [open, setOpen] = useState(false);
  const [typed, setTyped] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const router = useRouter();
  const close = () => { setOpen(false); setTyped(''); setError(null); };

  return (
    <>
      <button type="button" className={ui.btn} onClick={() => setOpen(true)}>Anonimizar…</button>
      <Dialog open={open} title="Anonimizar ficha" onClose={close}>
        <form className={ui.form} onSubmit={(e) => {
          e.preventDefault();
          start(async () => {
            const r = await anonymiseAthlete(id);
            if (r.ok) router.push('/atletas'); else setError(r.error);
          });
        }}>
          <p>
            Apaga de vez o nome, contactos, dados privados e notas médicas de <b>{fullName}</b>. Ficam só o ano de nascimento,
            o grupo e os resultados, sem nome. Não se pode desfazer.
          </p>
          <label>Nome completo do atleta
            <input value={typed} onChange={(e) => setTyped(e.target.value)} autoComplete="off" placeholder={fullName} />
          </label>
          {error && <p className="error" role="alert">{error}</p>}
          <div className={ui.actions}>
            <button type="button" className={ui.btn} onClick={close}>Cancelar</button>
            <button type="submit" className={`${ui.btn} ${ui.danger}`} disabled={pending || typed.trim() !== fullName}>Anonimizar</button>
          </div>
        </form>
      </Dialog>
    </>
  );
}
