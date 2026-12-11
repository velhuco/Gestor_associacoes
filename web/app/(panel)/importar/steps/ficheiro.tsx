'use client';
import { useId, useState } from 'react';
import { KINDS, type ImportKind, splitFullName, templateCsv } from '@/lib/import/kinds';
import { aliasMap, applyMapping, autoMap, type HeaderAlias, type ImportColumn } from '@/lib/import/map';
import { parseFile } from '@/lib/import/parse';
import s from '../page.module.css';
import type { GroupList, Loaded } from '../wizard';
import { download } from './download';

const LIST_KEYS = new Set(['ftp_licence', 'first_name', 'last_name', 'full_name', 'date_of_birth', 'group_name', 'exception_kind', 'exception_reason']);

type Props = {
  kind: ImportKind;
  setKind: (k: ImportKind) => void;
  columns: ImportColumn[];
  athleteColumns: ImportColumn[];
  aliasRows: HeaderAlias[];
  file: Loaded | null;
  setFile: (f: Loaded | null) => void;
  sheetIdx: number;
  setSheetIdx: (i: number) => void;
  groupList: GroupList | null;
  setGroupList: (g: GroupList | null) => void;
  onNext: () => void;
  setError: (m: string) => void;
};

export function Ficheiro(p: Props) {
  const id = useId();
  const [loading, setLoading] = useState(false);
  const [dragging, setDragging] = useState(false);
  const sheets = p.file?.parsed.sheets ?? [];
  const sheet = sheets[p.sheetIdx];

  async function load(f: File | undefined) {
    p.setError('');
    if (!f) { p.setFile(null); return; }
    setLoading(true);
    try {
      const parsed = await parseFile(f);
      const first = parsed.sheets.findIndex((x) => x.rows.length > 0);
      p.setFile({ name: f.name, parsed });
      if (first > 0) p.setSheetIdx(first);
      if (first < 0) p.setError('O ficheiro não tem linhas com dados por baixo dos cabeçalhos.');
    } catch (e) {
      p.setFile(null);
      p.setError(e instanceof Error ? e.message : 'Não foi possível ler o ficheiro.');
    } finally {
      setLoading(false);
    }
  }

  async function loadGroupList(f: File | undefined) {
    p.setError('');
    if (!f) { p.setGroupList(null); return; }
    try {
      const sh = (await parseFile(f)).sheets.find((x) => x.rows.length > 0);
      const cols = p.athleteColumns.filter((c) => LIST_KEYS.has(c.key));
      const mapping = sh ? autoMap(sh.headers, cols, aliasMap(p.aliasRows, 'athletes')) : {};
      if (!sh || !Object.values(mapping).includes('group_name')) {
        p.setGroupList(null);
        p.setError('A lista atleta → grupo tem de ter uma coluna "Grupo".');
        return;
      }
      p.setGroupList({ name: f.name, rows: applyMapping(sh.rows, mapping).map(splitFullName) });
    } catch (e) {
      p.setGroupList(null);
      p.setError(e instanceof Error ? e.message : 'Não foi possível ler a lista.');
    }
  }

  return (
    <div className="grid g2">
      <div className="card">
        <label className={s.field} htmlFor={`${id}-kind`}>O que vai importar?</label>
        <select id={`${id}-kind`} className={s.control} value={p.kind} onChange={(e) => p.setKind(e.target.value as ImportKind)}>
          {KINDS.map((k) => <option key={k.kind} value={k.kind}>{k.label}</option>)}
        </select>
        <p className="muted">Ordem recomendada: atletas → assiduidade → provas → testes / avaliações / dados biométricos (o histórico liga-se a atletas já importados por licença FTP ou nome + data de nascimento).</p>

        <label className={s.field} htmlFor={`${id}-file`}>Ficheiro (.xlsx ou .csv)</label>
        <div
          className={[s.drop, dragging && s.dragging].filter(Boolean).join(' ')}
          onDragOver={(e) => { e.preventDefault(); setDragging(true); }}
          onDragLeave={() => setDragging(false)}
          onDrop={(e) => { e.preventDefault(); setDragging(false); void load(e.dataTransfer.files[0]); }}
        >
          <span>Arraste o ficheiro para aqui ou clique para escolher</span>
          <input
            id={`${id}-file`} type="file" accept=".xlsx,.csv,text/csv,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            onChange={(e) => void load(e.target.files?.[0])}
          />
        </div>
        {loading && <p className="muted" role="status">A ler o ficheiro…</p>}
        {p.file && sheet && (
          <p className="muted">
            Selecionado: <b>{p.file.name}</b> · {sheets.length} {sheets.length === 1 ? 'folha' : 'folhas'} ·{' '}
            <span>{sheet.name} ({sheet.rows.length} linhas)</span>
          </p>
        )}
        {sheets.length > 1 && (
          <>
            <label className={s.field} htmlFor={`${id}-sheet`}>Folha</label>
            <select id={`${id}-sheet`} className={s.control} value={p.sheetIdx} onChange={(e) => p.setSheetIdx(Number(e.target.value))}>
              {sheets.map((x, i) => <option key={x.name + i} value={i}>{x.name} ({x.rows.length} linhas)</option>)}
            </select>
          </>
        )}

        {p.kind === 'athletes' && (
          <>
            <label className={s.field} htmlFor={`${id}-list`}>Lista atleta → grupo (opcional)</label>
            <input id={`${id}-list`} type="file" accept=".xlsx,.csv" onChange={(e) => void loadGroupList(e.target.files?.[0])} />
            <p className="muted">
              {p.groupList
                ? <>Lista: <b>{p.groupList.name}</b> · {p.groupList.rows.length} linhas</>
                : 'Ficheiro separado com a distribuição pelos grupos (colunas Nome, Apelido ou Nome completo, Data de nascimento ou Licença FTP, e Grupo).'}
            </p>
          </>
        )}

        <div className={s.actions}>
          <button className="btn primary" type="button" disabled={!sheet || sheet.rows.length === 0 || loading} onClick={p.onNext}>Seguinte</button>
        </div>
      </div>

      <div className="card">
        <h3>Modelo</h3>
        <p>O modelo tem as colunas que a importação reconhece, com os mesmos nomes da exportação: exportar → editar no Excel → reimportar.</p>
        <button
          className="btn" type="button"
          onClick={() => download(`modelo_${p.kind}.csv`, templateCsv(p.columns))}
        >Descarregar modelo .csv</button>
        <h3>Regras</h3>
        <ul className={`muted ${s.rules}`}>
          <li>Nada é gravado antes da pré-visualização (simulação).</li>
          <li>Correspondência: licença FTP; senão nome + apelido + data de nascimento (sem acentos).</li>
          <li>Atualizações só escrevem campos não vazios; nada é apagado.</li>
          <li>Gravação tudo-ou-nada, registada no registo de alterações.</li>
          <li>Datas em dd/mm/aaaa; as linhas vazias são ignoradas e os números de linha são os do Excel.</li>
        </ul>
      </div>
    </div>
  );
}
