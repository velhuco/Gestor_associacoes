'use client';
import { useActionState, useState } from 'react';
import { saveSettings, type FormState } from './actions';
import s from './definicoes.module.css';

type Props = {
  clubName: string;
  primaryColor: string;
  groupMode: 'open' | 'by_group';
  defaultGroupId: string;
  alavanca: string;
  groups: { id: string; name: string }[];
};

export function SettingsForm(p: Props) {
  const [state, action, pending] = useActionState<FormState, FormData>(saveSettings, null);
  const [mode, setMode] = useState(p.groupMode);
  const saved = p.groupMode; // refreshed by revalidatePath after a successful save

  return (
    <form action={action} className={s.form}>
      <section>
        <h2>Identidade</h2>
        <label className={s.field}>Nome do clube
          <input name="club_name" defaultValue={p.clubName} required maxLength={100} />
        </label>
        <label className={s.field}>Cor principal
          <input name="primary_color" type="color" defaultValue={p.primaryColor} />
        </label>
      </section>

      <section>
        <h2>Edição</h2>
        <fieldset className={s.choices}>
          <legend>Modo de grupos</legend>
          <label><input type="radio" name="group_mode" value="open" checked={mode === 'open'} onChange={() => setMode('open')} />
            {' '}<b>Aberto (open)</b>: todos os treinadores veem e editam todos os atletas; os grupos são etiquetas.</label>
          <label><input type="radio" name="group_mode" value="by_group" checked={mode === 'by_group'} onChange={() => setMode('by_group')} />
            {' '}<b>Por grupo (by_group)</b>: cada treinador edita só os seus grupos; regras de idade, exceções e mudança de época ativas.</label>
        </fieldset>
        {mode !== saved && (
          <div className={s.warn} role="alert">
            {mode === 'open'
              ? 'No modo aberto todos os treinadores passam a ver e editar todos os atletas (incluindo as notas médicas), e a mudança de época fica desativada.'
              : 'No modo por grupo cada treinador deixa de ver os atletas dos outros grupos, e só o administrador muda atletas de grupo.'}
            <label className={s.confirm}><input type="checkbox" name="confirm_mode" /> Confirmo a mudança do modo de grupos</label>
          </div>
        )}
        <label className={s.field}>Grupo predefinido (atletas da escola sem grupo)
          <select name="default_group_id" defaultValue={p.defaultGroupId}>
            <option value="">Nenhum</option>
            {p.groups.map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
          </select>
        </label>
      </section>

      <section>
        <h2>Dados biométricos: fórmula da &quot;Alavanca&quot;</h2>
        <fieldset className={s.choices}>
          <legend className="muted">Os outros índices (IMC, categoria OMS, córmico, esquélico, maturação/PHV) são sempre calculados.</legend>
          <label><input type="radio" name="alavanca_formula" value="esquelico" defaultChecked={p.alavanca === 'esquelico'} />
            {' '}Índice esquélico (Manouvrier): (altura − altura sentado) / altura sentado × 100</label>
          <label><input type="radio" name="alavanca_formula" value="perna_altura" defaultChecked={p.alavanca === 'perna_altura'} />
            {' '}Perna / altura: comprimento da perna / altura</label>
          <label><input type="radio" name="alavanca_formula" value="manual" defaultChecked={p.alavanca === 'manual'} />
            {' '}Manual: o treinador introduz o valor</label>
        </fieldset>
      </section>

      <div className="row">
        <button className="btn primary" type="submit" disabled={pending}>{pending ? 'A guardar…' : 'Guardar definições'}</button>
        {state && <span className={state.ok ? s.ok : 'error'} role="status">{state.message}</span>}
      </div>
    </form>
  );
}
