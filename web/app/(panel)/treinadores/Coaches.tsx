'use client';
import { useId, useState, useTransition, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { createCoach, resetCoachPassword, setCoachActive, setCoachGroups, type ActionResult } from './actions';
import { PasswordDialog } from './PasswordDialog';
import s from './page.module.css';

export type CoachRow = {
  id: string;
  name: string;
  email: string;
  role: 'admin' | 'coach';
  active: boolean;
  mustChangePassword: boolean;
  biometric: string | null;
  appVersion: string | null;
  groupIds: string[];
};
type Group = { id: string; name: string };

const BIOMETRIC: Record<string, string> = { strong: 'forte', weak: 'fraca', pattern: 'padrão' };

function Status({ c }: { c: CoachRow }) {
  if (!c.active) return <span className="chip err">Desativado</span>;
  if (c.role === 'admin') return <span className="chip">Admin</span>;
  if (c.mustChangePassword) return <span className="chip warn">Muda palavra-passe</span>;
  return <span className="chip ok">Ativo</span>;
}

function GroupChecks({ groups, checked, onChange, name }: {
  groups: Group[]; checked?: string[]; onChange?: (ids: string[]) => void; name?: string;
}) {
  if (groups.length === 0) return <p className="muted">Ainda não há grupos.</p>;
  return (
    <div className={s.checks}>
      {groups.map((g) => (
        <label key={g.id}>
          <input
            type="checkbox" name={name} value={g.id}
            {...(checked && onChange ? {
              checked: checked.includes(g.id),
              onChange: (e) => onChange(e.target.checked ? [...checked, g.id] : checked.filter((x) => x !== g.id)),
            } : {})}
          /> {g.name}
        </label>
      ))}
    </div>
  );
}

function NewCoachForm({ groups, onCreated }: { groups: Group[]; onCreated: (name: string, password: string) => void }) {
  const id = useId();
  const [role, setRole] = useState('coach');
  const [error, setError] = useState('');
  const [busy, start] = useTransition();

  function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = e.currentTarget;
    const data = new FormData(form);
    setError('');
    start(async () => {
      const r = await createCoach(data);
      if (!r.ok) { setError(r.error); return; }
      form.reset();
      setRole('coach');
      onCreated(String(data.get('full_name')), r.password!);
    });
  }

  return (
    <Card>
      <form aria-labelledby={`${id}-t`} onSubmit={submit} className={s.form}>
        <h2 id={`${id}-t`} className={s.cardTitle}>Novo treinador</h2>
        <label htmlFor={`${id}-n`}>Nome</label>
        <input id={`${id}-n`} name="full_name" required autoComplete="off" />
        <label htmlFor={`${id}-e`}>Email (para entrar)</label>
        <input id={`${id}-e`} name="email" type="email" required autoComplete="off" />
        <label htmlFor={`${id}-r`}>Papel</label>
        <select id={`${id}-r`} name="role" value={role} onChange={(e) => setRole(e.target.value)}>
          <option value="coach">Treinador</option>
          <option value="admin">Administrador</option>
        </select>
        {role === 'coach' ? (
          <fieldset className={s.fieldset}>
            <legend>Grupos</legend>
            <GroupChecks groups={groups} name="group_ids" />
          </fieldset>
        ) : <p className="muted">O administrador vê todos os grupos e precisa de verificação em dois passos no painel.</p>}
        {error && <p className="error" role="alert">{error}</p>}
        <p><Button variant="primary" type="submit" disabled={busy}>{busy ? 'A criar…' : 'Criar conta'}</Button></p>
        <p className="muted">É gerada uma palavra-passe temporária, mostrada só uma vez. Nenhum email é enviado.</p>
      </form>
    </Card>
  );
}

function EditDialog({ coach, groups, isSelf, onClose, onPassword }: {
  coach: CoachRow; groups: Group[]; isSelf: boolean; onClose: () => void; onPassword: (password: string) => void;
}) {
  const id = useId();
  const [checked, setChecked] = useState(coach.groupIds);
  const [msg, setMsg] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, start] = useTransition();

  const run = (fn: () => Promise<ActionResult>, okText: string, after?: (r: ActionResult & { ok: true }) => void) => {
    setMsg(null);
    start(async () => {
      const r = await fn();
      if (!r.ok) { setMsg({ ok: false, text: r.error }); return; }
      if (after) after(r); else setMsg({ ok: true, text: okText });
    });
  };

  return (
    <div className={s.backdrop}>
      <div className={s.dialog} role="dialog" aria-modal="true" aria-labelledby={`${id}-t`}>
        <h2 id={`${id}-t`} className={s.cardTitle}>Editar {coach.name}</h2>
        <p className="muted">{coach.email} · <Status c={coach} /></p>
        {coach.role === 'coach' && (
          <fieldset className={s.fieldset}>
            <legend>Grupos</legend>
            <GroupChecks groups={groups} checked={checked} onChange={setChecked} />
            <p><Button small disabled={busy} onClick={() => run(() => setCoachGroups(coach.id, checked), 'Grupos guardados.')}>Guardar grupos</Button></p>
          </fieldset>
        )}
        <h3 className={s.subTitle}>Conta</h3>
        <div className="row">
          <Button small disabled={busy || !coach.active}
            onClick={() => run(() => resetCoachPassword(coach.id), '', (r) => onPassword(r.password!))}>
            Repor palavra-passe
          </Button>
          {!isSelf && (coach.active ? (
            <Button small disabled={busy} onClick={() => run(() => setCoachActive(coach.id, false), 'Conta desativada; as sessões foram terminadas.')}>Desativar</Button>
          ) : (
            <Button small disabled={busy} onClick={() => run(() => setCoachActive(coach.id, true), 'Conta reativada.')}>Reativar</Button>
          ))}
        </div>
        {msg && <p className={msg.ok ? s.ok : 'error'} role={msg.ok ? 'status' : 'alert'}>{msg.text}</p>}
        <p className="muted">Repor gera uma nova palavra-passe temporária e termina as sessões abertas. Desativar revoga a sessão.</p>
        <div className="row"><span className="spacer" /><Button onClick={onClose}>Fechar</Button></div>
      </div>
    </div>
  );
}

export function Coaches({ coaches, groups, selfId }: { coaches: CoachRow[]; groups: Group[]; selfId: string }) {
  const [showNew, setShowNew] = useState(false);
  const [editId, setEditId] = useState<string | null>(null);
  const [shown, setShown] = useState<{ title: string; name: string; password: string } | null>(null);
  const groupName = new Map(groups.map((g) => [g.id, g.name]));
  const editing = coaches.find((c) => c.id === editId);

  return (
    <>
      <Card className="card-table">
        <div className="row">
          <h2 className={s.cardTitle}>Treinadores</h2>
          <span className="spacer" />
          <Button variant="primary" onClick={() => setShowNew((v) => !v)} aria-expanded={showNew}>+ Novo treinador</Button>
        </div>
        <table aria-label="Treinadores">
          <thead><tr><th>Nome</th><th>Grupos</th><th>Biometria</th><th>App</th><th>Estado</th><th></th></tr></thead>
          <tbody>
            {coaches.map((c) => (
              <tr key={c.id}>
                <td>{c.name}<br /><span className="muted">{c.email}</span></td>
                <td>{c.role === 'admin' ? '(todos)' : c.groupIds.map((g) => groupName.get(g)).filter(Boolean).join(', ') || '—'}</td>
                <td>{c.biometric ? BIOMETRIC[c.biometric] ?? c.biometric : '—'}</td>
                <td>{c.appVersion ?? '—'}</td>
                <td><Status c={c} /></td>
                <td>{c.id !== selfId && <Button small onClick={() => setEditId(c.id)}>Editar</Button>}</td>
              </tr>
            ))}
          </tbody>
        </table>
        {coaches.length === 0 && <p className="muted">Ainda não há contas.</p>}
        <p className="muted">Biometria: &quot;forte&quot; = token ligado à chave biométrica; &quot;fraca&quot; = biometria só como portão da app; &quot;padrão&quot; = telemóvel sem biometria, desbloqueado com um padrão da app. Desativar revoga a sessão.</p>
      </Card>
      {showNew && (
        <NewCoachForm groups={groups} onCreated={(name, password) => {
          setShowNew(false);
          setShown({ title: 'Conta criada', name, password });
        }} />
      )}
      {editing && (
        <EditDialog key={editing.id} coach={editing} groups={groups} isSelf={editing.id === selfId}
          onClose={() => setEditId(null)}
          onPassword={(password) => { setEditId(null); setShown({ title: 'Nova palavra-passe', name: editing.name, password }); }} />
      )}
      {shown && <PasswordDialog {...shown} onClose={() => setShown(null)} />}
    </>
  );
}
