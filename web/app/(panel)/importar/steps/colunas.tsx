'use client';
import type { ImportKind } from '@/lib/import/kinds';
import type { ImportColumn, Match } from '@/lib/import/map';
import type { ParsedSheet } from '@/lib/import/parse';
import s from '../page.module.css';

type Props = {
  kind: ImportKind;
  sheet: ParsedSheet;
  columns: ImportColumn[];
  matches: Record<string, Match>;
  mapping: Record<string, string | null>;
  setMapping: (m: Record<string, string | null>) => void;
  groupMode: 'open' | 'by_group';
  hasGroupList: boolean;
  busy: boolean;
  onBack: () => void;
  onNext: () => void;
};

const fieldLabel = (c: ImportColumn) =>
  (c.key === 'full_name' ? 'Nome completo (dividido em nome + apelido)' : c.header_pt) + (c.required ? ' *' : '');

export function Colunas(p: Props) {
  const sorted = [...p.columns].sort((a, b) => a.sort - b.sort);
  const unmatched = p.sheet.headers.filter((h) => !p.matches[h]?.key);
  const matched = p.sheet.headers.filter((h) => p.matches[h]?.key);
  const example = (h: string) => p.sheet.rows.find((r) => r.cells[h])?.cells[h] ?? '';
  const missing = sorted.filter((c) => c.required && !Object.values(p.mapping).includes(c.key));
  const mapped = new Set(Object.values(p.mapping));

  function row(h: string) {
    const value = p.mapping[h] ?? '';
    const auto = p.matches[h];
    const chip = auto?.key && auto.key === value ? <span className="chip ok">{auto.how}</span>
      : value ? <span className="chip">escolhido</span>
      : auto?.key ? <span className="chip">ignorada</span>
      : <span className="chip warn">por associar</span>;
    return (
      <tr key={h}>
        <td>{h}</td>
        <td>{example(h) || '—'}</td>
        <td>
          <select
            className={s.cellSelect} aria-label={`Campo para a coluna ${h}`} value={value}
            onChange={(e) => p.setMapping({ ...p.mapping, [h]: e.target.value || null })}
          >
            <option value="">{auto?.key || value ? 'Ignorar esta coluna' : '— escolher — (ou ignorar)'}</option>
            {sorted.map((c) => (
              <option key={c.key} value={c.key} disabled={c.key !== value && mapped.has(c.key)}>{fieldLabel(c)}</option>
            ))}
          </select>
        </td>
        <td>{chip}</td>
      </tr>
    );
  }

  const head = <thead><tr><th>Coluna no ficheiro</th><th>Exemplo</th><th>Campo</th><th>Como foi associado</th></tr></thead>;

  return (
    <div className="card">
      <p>Correspondência automática pelos cabeçalhos (e sinónimos conhecidos). Associe as colunas que faltam ou deixe-as ignoradas.</p>
      {unmatched.length === 0 ? (
        <p><b>Todas as colunas foram associadas automaticamente.</b></p>
      ) : (
        <table data-testid="unmatched">
          {head}
          <tbody>{unmatched.map(row)}</tbody>
        </table>
      )}
      {matched.length > 0 && (
        <details className={s.details}>
          <summary>{matched.length} {matched.length === 1 ? 'coluna associada' : 'colunas associadas'} automaticamente</summary>
          <table>
            {head}
            <tbody>{matched.map(row)}</tbody>
          </table>
        </details>
      )}
      {p.kind === 'athletes' && !mapped.has('group_name') && (
        <p className="muted">
          Sem coluna &quot;Grupo&quot;: {p.hasGroupList ? 'usa a lista atleta → grupo, senão ' : ''}as regras de idade
          {p.groupMode === 'open' ? '; em modo aberto, o grupo predefinido' : ''}.
        </p>
      )}
      {missing.length > 0 && (
        <p className="muted">Campos obrigatórios sem coluna: {missing.map((c) => c.header_pt).join(', ')}. Todas as linhas ficarão com erro.</p>
      )}
      <div className={s.actions}>
        <button className="btn" type="button" onClick={p.onBack} disabled={p.busy}>Anterior</button>
        <button className="btn primary" type="button" onClick={p.onNext} disabled={p.busy}>
          {p.busy ? 'A simular…' : 'Simular importação'}
        </button>
      </div>
    </div>
  );
}
