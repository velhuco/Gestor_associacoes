'use client';

import { useRouter } from 'next/navigation';
import { useEffect, useState, useTransition } from 'react';
import { bulkDeactivate, bulkMove } from '../actions';
import { Dialog } from './Dialog';
import s from './atletas.module.css';

// Row checkboxes live in the server-rendered table and point at this form with form="bulk".
const SELECTOR = 'input[type=checkbox][form=bulk][name=ids]';

function boxes(): HTMLInputElement[] {
  return [...document.querySelectorAll<HTMLInputElement>(SELECTOR)];
}

export function SelectAll() {
  return (
    <input type="checkbox" aria-label="Selecionar todos" onChange={(e) => {
      for (const b of boxes()) b.checked = e.target.checked;
      document.dispatchEvent(new Event('bulk-change'));
    }} />
  );
}

export function BulkBar({ shown, total, groups }: { shown: number; total: number; groups: { id: string; name: string }[] }) {
  const [selected, setSelected] = useState<string[]>([]);
  const [moving, setMoving] = useState(false);
  const [group, setGroup] = useState('');
  const [reason, setReason] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const router = useRouter();

  useEffect(() => {
    const read = () => setSelected(boxes().filter((b) => b.checked).map((b) => b.value));
    const onChange = (e: Event) => { if ((e.target as Element | null)?.matches?.(SELECTOR)) read(); };
    document.addEventListener('change', onChange);
    document.addEventListener('bulk-change', read);
    return () => { document.removeEventListener('change', onChange); document.removeEventListener('bulk-change', read); };
  }, []);

  function done(r: { ok: boolean; error?: string }) {
    if (!r.ok) { setError(r.error ?? 'Erro'); return; }
    for (const b of document.querySelectorAll<HTMLInputElement>('input[type=checkbox][form=bulk], input[aria-label="Selecionar todos"]')) b.checked = false;
    setSelected([]); setMoving(false); setGroup(''); setReason(''); setError(null);
    router.refresh();
  }

  return (
    <form id="bulk" className={s.bulk} onSubmit={(e) => e.preventDefault()}>
      <span className="muted">{shown} de {total} pessoas · selecionados: {selected.length}</span>
      <span className="spacer" />
      <button type="button" className={`${s.btn} ${s.small}`} disabled={!selected.length || pending} onClick={() => setMoving(true)}>Mudar de grupo…</button>
      <button type="button" className={`${s.btn} ${s.small}`} disabled={!selected.length || pending}
        onClick={() => start(async () => done(await bulkDeactivate(selected)))}>Desativar</button>
      {error && !moving && <p className="error" role="alert">{error}</p>}
      {moving && (
        <Dialog open title={`Mudar ${selected.length} de grupo`} onClose={() => { setMoving(false); setError(null); }}>
          <div className={s.form}>
            <label>Novo grupo
              <select value={group} onChange={(e) => setGroup(e.target.value)}>
                <option value="">Escolha o grupo</option>
                {groups.map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
              </select>
            </label>
            <label>Motivo
              <textarea rows={3} value={reason} onChange={(e) => setReason(e.target.value)} placeholder="Fica no registo de alterações" />
            </label>
            <p className="muted">Sócios fora da escola não têm grupo e ficam sem grupo.</p>
            {error && <p className="error" role="alert">{error}</p>}
            <div className={s.actions}>
              <button type="button" className={s.btn} onClick={() => setMoving(false)}>Cancelar</button>
              <button type="button" className={`${s.btn} ${s.primary}`} disabled={pending || !group || !reason.trim()}
                onClick={() => start(async () => done(await bulkMove(selected, group, reason)))}>Mudar</button>
            </div>
          </div>
        </Dialog>
      )}
    </form>
  );
}
