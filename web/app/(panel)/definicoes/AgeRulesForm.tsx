'use client';
import { useActionState } from 'react';
import { saveAgeRules, type FormState } from './actions';
import s from './definicoes.module.css';

type Rule = { id: string; name: string; min: number | null; max: number | null };

export function AgeRulesForm({ rules }: { rules: Rule[] }) {
  const [state, action, pending] = useActionState<FormState, FormData>(saveAgeRules, null);
  return (
    <form action={action}>
      <table>
        <thead><tr><th>Grupo</th><th>Idade mín.</th><th>Idade máx.</th></tr></thead>
        <tbody>
          {rules.map((r) => (
            <tr key={r.id}>
              <td>{r.name}<input type="hidden" name="group_id" value={r.id} /></td>
              <td><input className={s.age} name={`min_${r.id}`} type="number" min={0} max={99} defaultValue={r.min ?? ''} aria-label={`Idade mínima de ${r.name}`} /></td>
              <td><input className={s.age} name={`max_${r.id}`} type="number" min={0} max={99} defaultValue={r.max ?? ''} aria-label={`Idade máxima de ${r.name}`} /></td>
            </tr>
          ))}
        </tbody>
      </table>
      <p className="muted">Idade = idade atingida a 31 de dezembro do ano da época. Usadas para propor grupos (importação, novo atleta) e,
        no modo por grupo, para a mudança de época. Deixe as duas vazias para um grupo sem regra.</p>
      <div className="row">
        <button className="btn" type="submit" disabled={pending}>{pending ? 'A guardar…' : 'Guardar regras de idade'}</button>
        {state && <span className={state.ok ? s.ok : 'error'} role="status">{state.message}</span>}
      </div>
    </form>
  );
}
