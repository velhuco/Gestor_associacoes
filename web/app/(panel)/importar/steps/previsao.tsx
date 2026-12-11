'use client';
import { useId, useState } from 'react';
import { countByStatus, errorReportCsv, type ImportKind, type PreviewStatus } from '@/lib/import/kinds';
import s from '../page.module.css';
import type { Group, Line } from '../wizard';
import { download } from './download';

type Props = {
  kind: ImportKind;
  preview: Line[];
  rows: Record<string, string>[]; // mapped rows, same order as preview
  groups: Group[];
  busy: boolean;
  onBack: () => void;
  onReload: () => void;
  onSave: (excludeErrors: boolean) => void;
};

const CHIP: Record<PreviewStatus, { label: string; cls: string }> = {
  novo: { label: 'Novo', cls: 'chip ok' },
  atualizar: { label: 'Atualizar', cls: 'chip' },
  erro: { label: 'Erro', cls: 'chip err' },
};

const BLOCKED = 'Corrija os erros no ficheiro e volte a carregar';

function personName(r: Record<string, string> | undefined): string {
  if (!r) return '—';
  const n = [r.first_name, r.last_name].filter(Boolean).join(' ') || r.full_name || '';
  return n || (r.ftp_licence ? `Licença ${r.ftp_licence}` : '—');
}

export function Previsao(p: Props) {
  const id = useId();
  const [show, setShow] = useState<'' | PreviewStatus>('');
  const [exclude, setExclude] = useState(false);
  const counts = countByStatus(p.preview);
  const groupName = new Map(p.groups.map((g) => [g.id, g.name]));
  const athletes = p.kind === 'athletes';
  const toSave = p.preview.length - (exclude ? counts.erro : 0);
  const blocked = counts.erro > 0 && !exclude;
  const visible = p.preview.map((r, i) => ({ r, i })).filter(({ r }) => !show || r.status === show);

  return (
    <>
      <div className="row">
        <span className="chip ok">Novo: {counts.novo}</span>
        {athletes && <span className="chip">Atualizar: {counts.atualizar}</span>}
        <span className="chip err">Erro: {counts.erro}</span>
        <span className="spacer" />
        <label className="muted" htmlFor={`${id}-show`}>Mostrar</label>
        <select id={`${id}-show`} className={s.cellSelect} value={show} onChange={(e) => setShow(e.target.value as '' | PreviewStatus)}>
          <option value="">Todas</option>
          <option value="erro">Só erros</option>
          <option value="novo">Só novos</option>
          {athletes && <option value="atualizar">Só atualizações</option>}
        </select>
      </div>
      <div className={s.scroll}>
        <table>
          <thead>
            <tr><th>Linha</th><th>Resultado</th><th>{athletes ? 'Nome' : 'Atleta'}</th><th>{athletes ? 'Data nasc.' : 'Data'}</th><th>Grupo</th><th>Detalhe</th></tr>
          </thead>
          <tbody>
            {visible.map(({ r, i }) => {
              const row = p.rows[i];
              return (
                <tr key={r.row_no}>
                  <td>{r.line}</td>
                  <td><span className={CHIP[r.status].cls}>{CHIP[r.status].label}</span></td>
                  <td>{personName(row)}</td>
                  <td>{(athletes ? row?.date_of_birth : row?.date ?? row?.session_date) || '—'}</td>
                  <td>{r.group_id ? groupName.get(r.group_id) ?? '—' : '—'}</td>
                  <td>{r.messages?.join(' · ') || (r.status === 'atualizar' ? 'Corresponde a um atleta existente' : '—')}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {visible.length === 0 && <p className="muted">Nenhuma linha com este resultado.</p>}

      <div className={`card ${s.blocked}`}>
        {counts.erro > 0 ? (
          <>
            <p style={{ margin: 0 }}>
              <b>{counts.erro} {counts.erro === 1 ? 'erro bloqueia' : 'erros bloqueiam'} a gravação.</b>{' '}
              <span>{BLOCKED}</span>, ou exclua as linhas com erro.
            </p>
            <label className={s.check}>
              <input type="checkbox" checked={exclude} onChange={(e) => setExclude(e.target.checked)} />
              Excluir linhas com erro e gravar as restantes
            </label>
          </>
        ) : (
          <p style={{ margin: 0 }}>Sem erros. A gravação é feita de uma vez: ou todas as linhas, ou nenhuma.</p>
        )}
        <div className={s.actions}>
          <button className="btn" type="button" onClick={p.onBack} disabled={p.busy}>Anterior</button>
          <button className="btn" type="button" onClick={p.onReload} disabled={p.busy}>Carregar outro ficheiro</button>
          {counts.erro > 0 && (
            <button className="btn" type="button" onClick={() => download('erros_importacao.csv', errorReportCsv(p.preview))}>
              Descarregar relatório de erros
            </button>
          )}
          <button
            className="btn primary" type="button" disabled={blocked || toSave === 0 || p.busy}
            title={blocked ? BLOCKED : undefined} onClick={() => p.onSave(exclude)}
          >
            {p.busy ? 'A gravar…' : `Gravar ${toSave} ${toSave === 1 ? 'linha' : 'linhas'}`}
          </button>
        </div>
      </div>
    </>
  );
}
