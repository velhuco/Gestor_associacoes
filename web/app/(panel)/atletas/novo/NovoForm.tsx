'use client';

import Link from 'next/link';
import { useActionState, useState } from 'react';
import { createAthlete, type CreateState } from '../actions';
import ui from '../_components/atletas.module.css';

export function NovoForm({ groups, openMode }: { groups: { id: string; name: string }[]; openMode: boolean }) {
  const [state, action, pending] = useActionState<CreateState, FormData>(createAthlete, { error: null });
  const [inSchool, setInSchool] = useState(true);
  return (
    <form action={action} className={ui.form} style={{ maxWidth: 520 }}>
      <label>Nome<input name="first_name" required autoComplete="off" /></label>
      <label>Apelido<input name="last_name" required autoComplete="off" /></label>
      <label>Data de nascimento<input name="date_of_birth" type="date" /></label>
      <label>Sexo
        <select name="sex" defaultValue="">
          <option value="">—</option><option value="M">M</option><option value="F">F</option><option value="O">Outro</option>
        </select>
      </label>
      <label>Contacto principal<input name="phone" autoComplete="off" /></label>
      <label className={ui.check}><input type="checkbox" name="in_school" checked={inSchool} onChange={(e) => setInSchool(e.target.checked)} /> Atleta da escola</label>
      <label className={ui.check}><input type="checkbox" name="is_member" /> Sócio do clube</label>
      {inSchool && (
        <label>Grupo
          <select name="group_id" defaultValue="" required={!openMode}>
            <option value="">{openMode ? 'Grupo por omissão do clube' : 'Escolha o grupo'}</option>
            {groups.map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
          </select>
        </label>
      )}
      {state.error && <p className="error" role="alert">{state.error}</p>}
      <div className={ui.actions} style={{ justifyContent: 'flex-start' }}>
        <button className={`${ui.btn} ${ui.primary}`} type="submit" disabled={pending}>{pending ? 'A criar…' : 'Criar ficha'}</button>
        <Link className={ui.btn} href="/atletas">Cancelar</Link>
      </div>
    </form>
  );
}
