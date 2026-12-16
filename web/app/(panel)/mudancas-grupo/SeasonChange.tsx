'use client';
import { useState, useTransition } from 'react';
import { applySeasonChange } from './actions';
import { buildSeasonChange, defaultChecked, type Decision, type PreviewRow } from './plan';
import s from './mudancas.module.css';

type Props = { seasonId: string; rows: PreviewRow[]; groupNames: Record<string, string> };

export function SeasonChange({ seasonId, rows, groupNames }: Props) {
  const [decisions, setDecisions] = useState<Record<string, Decision>>(
    () => Object.fromEntries(rows.map((r) => [r.athlete_id, { checked: defaultChecked(r), reason: '' }])));
  const [msg, setMsg] = useState<{ ok: boolean; text: string } | null>(null);
  const [pending, start] = useTransition();
  const g = (id: string | null) => (id ? groupNames[id] ?? '—' : '—');
  const set = (id: string, d: Partial<Decision>) => setDecisions((p) => ({ ...p, [id]: { ...p[id], ...d } }));

  const moves = rows.filter((r) => r.kind === 'move');
  const exceptions = rows.filter((r) => r.kind === 'exception');
  const noRule = rows.filter((r) => r.kind === 'no_rule');
  const count = rows.filter((r) => r.kind !== 'no_rule' && decisions[r.athlete_id]?.checked).length;

  function confirm() {
    const plan = buildSeasonChange(rows, decisions);
    if (!plan.ok) {
      setMsg({ ok: false, text: `Indique o motivo para: ${plan.missingReason.join(', ')}` });
      return;
    }
    setMsg(null);
    start(async () => {
      const r = await applySeasonChange({ seasonId, moves: plan.moves, newExceptions: plan.newExceptions, endExceptions: plan.endExceptions });
      setMsg(r.ok ? { ok: true, text: `Mudança de época aplicada: ${r.moved} atleta(s) mudado(s) de grupo.` } : { ok: false, text: r.message });
    });
  }

  return (
    <>
      <h2>Mudanças pela idade (marcadas por omissão)</h2>
      {moves.length === 0 ? <p className="muted">Nenhum atleta muda de grupo pelas regras de idade.</p> : (
        <table>
          <thead><tr><th>Mudar</th><th>Atleta</th><th>Idade</th><th>Grupo atual</th><th>Grupo proposto</th><th>Se ficar: motivo</th></tr></thead>
          <tbody>
            {moves.map((r) => {
              const d = decisions[r.athlete_id];
              return (
                <tr key={r.athlete_id}>
                  <td><input type="checkbox" checked={d.checked} onChange={(e) => set(r.athlete_id, { checked: e.target.checked })} aria-label={`Mudar ${r.athlete_name}`} /></td>
                  <td>{r.athlete_name}</td>
                  <td>{r.age ?? '—'}</td>
                  <td>{g(r.current_group_id)}</td>
                  <td>{g(r.proposed_group_id)}</td>
                  <td>{d.checked ? <span className="muted">—</span> : (
                    <input className={s.reason} value={d.reason} onChange={(e) => set(r.athlete_id, { reason: e.target.value })}
                      placeholder="Motivo (cria uma exceção)" aria-label={`Motivo para ${r.athlete_name} ficar`} />
                  )}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      )}

      <h2>Exceções da época anterior (desmarcadas por omissão)</h2>
      {exceptions.length === 0 ? <p className="muted">Sem exceções ativas que contrariem as regras de idade.</p> : (
        <table>
          <thead><tr><th>Mudar</th><th>Atleta</th><th>Idade</th><th>Grupo atual</th><th>Grupo pela idade</th><th>Motivo da exceção</th></tr></thead>
          <tbody>
            {exceptions.map((r) => (
              <tr key={r.athlete_id}>
                <td><input type="checkbox" checked={decisions[r.athlete_id].checked} onChange={(e) => set(r.athlete_id, { checked: e.target.checked })} aria-label={`Mudar ${r.athlete_name}`} /></td>
                <td>{r.athlete_name}</td>
                <td>{r.age ?? '—'}</td>
                <td>{g(r.current_group_id)}</td>
                <td>{g(r.proposed_group_id)}</td>
                <td>{r.exception_reason ?? '—'}{decisions[r.athlete_id].checked && <span className="muted"> (a exceção termina)</span>}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}

      {noRule.length > 0 && (
        <details className={s.norule}>
          <summary>{noRule.length} atleta(s) sem regra de idade para a sua idade (não mudam)</summary>
          <ul>{noRule.map((r) => <li key={r.athlete_id}>{r.athlete_name} · {r.age ?? '—'} anos · {g(r.current_group_id)}</li>)}</ul>
        </details>
      )}

      <div className="row" style={{ marginTop: 14 }}>
        <button type="button" className="btn primary" onClick={confirm} disabled={pending}>
          {pending ? 'A aplicar…' : `Confirmar ${count} ${count === 1 ? 'mudança' : 'mudanças'}`}
        </button>
        <span className="muted">Aplicado numa só transação e registado no registo de alterações.</span>
      </div>
      {msg && <p className={msg.ok ? s.ok : 'error'} role="status">{msg.text}</p>}
    </>
  );
}
