'use client';
import { useState, useTransition, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { createGroup, saveGroupAges } from './actions';
import { formatAges, parseAgeRange } from './ages';
import s from './page.module.css';

export type GroupRow = {
  id: string;
  name: string;
  ages: string | null;
  coaches: string[];
  athletes: number;
  isDefault: boolean;
};

function AgesEditor({ g, onDone }: { g: GroupRow; onDone: () => void }) {
  const cur = parseAgeRange(g.ages);
  const [min, setMin] = useState(cur ? String(cur.min) : '');
  const [max, setMax] = useState(cur ? String(cur.max) : '');
  const [error, setError] = useState('');
  const [busy, start] = useTransition();

  function save(e: FormEvent) {
    e.preventDefault();
    setError('');
    start(async () => {
      const r = await saveGroupAges(g.id, min, max);
      if (!r.ok) { setError(r.error); return; }
      onDone();
    });
  }

  return (
    <form onSubmit={save}>
      <div className="row">
        <input className={s.ageInput} aria-label="Idade mínima" inputMode="numeric" value={min} onChange={(e) => setMin(e.target.value)} />
        –
        <input className={s.ageInput} aria-label="Idade máxima" inputMode="numeric" value={max} onChange={(e) => setMax(e.target.value)} />
        <Button small variant="primary" type="submit" disabled={busy}>Guardar</Button>
        <Button small type="button" onClick={onDone} disabled={busy}>Cancelar</Button>
      </div>
      {error && <p className="error" role="alert">{error}</p>}
      <p className="muted">Deixe as duas vazias para retirar a regra de idade.</p>
    </form>
  );
}

function NewGroupForm({ onDone }: { onDone: () => void }) {
  const [name, setName] = useState('');
  const [error, setError] = useState('');
  const [busy, start] = useTransition();

  function submit(e: FormEvent) {
    e.preventDefault();
    setError('');
    start(async () => {
      const r = await createGroup(name);
      if (!r.ok) { setError(r.error); return; }
      setName('');
      onDone();
    });
  }

  return (
    <form className={s.inline} onSubmit={submit}>
      <label>Nome do grupo
        <input value={name} onChange={(e) => setName(e.target.value)} required autoComplete="off" />
      </label>
      <Button variant="primary" type="submit" disabled={busy}>Criar grupo</Button>
      <Button type="button" onClick={onDone} disabled={busy}>Cancelar</Button>
      {error && <p className="error" role="alert">{error}</p>}
    </form>
  );
}

export function Groups({ groups, openMode }: { groups: GroupRow[]; openMode: boolean }) {
  const [editId, setEditId] = useState<string | null>(null);
  const [showNew, setShowNew] = useState(false);

  return (
    <Card className="card-table">
      <div className="row">
        <h2 className={s.cardTitle}>Grupos</h2>
        <span className="spacer" />
        <Button onClick={() => setShowNew((v) => !v)} aria-expanded={showNew}>+ Novo grupo</Button>
      </div>
      {showNew && <NewGroupForm onDone={() => setShowNew(false)} />}
      <table aria-label="Grupos">
        <thead><tr><th>Grupo</th><th>Idades (na época)</th><th>Treinadores</th><th>Atletas</th><th></th></tr></thead>
        <tbody>
          {groups.map((g) => (
            <tr key={g.id}>
              <td>{g.name} {g.isDefault && <span className="chip">predefinido</span>}</td>
              {editId === g.id ? (
                <td colSpan={4}><AgesEditor g={g} onDone={() => setEditId(null)} /></td>
              ) : (
                <>
                  <td>{formatAges(g.ages)}</td>
                  <td>{g.coaches.join(', ') || '—'}</td>
                  <td>{g.athletes}</td>
                  <td><Button small onClick={() => setEditId(g.id)}>Editar</Button></td>
                </>
              )}
            </tr>
          ))}
        </tbody>
      </table>
      <p className="muted">
        Idade = idade atingida a 31/12 do ano da época.
        {openMode
          ? ' Em modo aberto os grupos são apenas etiquetas para filtrar; as regras de idade só são usadas no modo por grupo.'
          : ' As regras de idade são usadas na mudança de época; não podem sobrepor-se entre grupos.'}
      </p>
    </Card>
  );
}
