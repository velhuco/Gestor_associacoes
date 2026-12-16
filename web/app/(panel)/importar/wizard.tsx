'use client';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { type ImportKind, type PreviewRow, toSheetLines } from '@/lib/import/kinds';
import { aliasMap, applyMapping, autoMapDetailed, type HeaderAlias, type ImportColumn, type Match } from '@/lib/import/map';
import type { ParsedFile } from '@/lib/import/parse';
import { type CommitResult, importCommit, importPreview } from '@/lib/import/rpc';
import s from './page.module.css';
import { Colunas } from './steps/colunas';
import { Concluido } from './steps/concluido';
import { Ficheiro } from './steps/ficheiro';
import { Previsao } from './steps/previsao';

const STEPS = ['Ficheiro', 'Colunas', 'Pré-visualização', 'Concluído'];

export type Group = { id: string; name: string };
export type Loaded = { name: string; parsed: ParsedFile };
export type GroupList = { name: string; rows: Record<string, string>[] };
export type Line = PreviewRow & { line: number };

type Props = {
  columns: Record<ImportKind, ImportColumn[]>;
  aliases: HeaderAlias[];
  groups: Group[];
  adminName: string;
  groupMode: 'open' | 'by_group';
};

export function Wizard({ columns, aliases, groups, adminName, groupMode }: Props) {
  const router = useRouter();
  const [step, setStep] = useState(1);
  const [kind, setKind] = useState<ImportKind>('athletes');
  const [file, setFile] = useState<Loaded | null>(null);
  const [sheetIdx, setSheetIdx] = useState(0);
  const [groupList, setGroupList] = useState<GroupList | null>(null);
  const [matches, setMatches] = useState<Record<string, Match>>({});
  const [mapping, setMapping] = useState<Record<string, string | null>>({});
  const [preview, setPreview] = useState<Line[]>([]);
  const [result, setResult] = useState<(CommitResult & { excluded: number }) | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  const sheet = file?.parsed.sheets[sheetIdx];
  const cols = columns[kind] ?? [];
  const list = kind === 'athletes' && groupList ? groupList.rows : null;

  function chooseFile(f: Loaded | null) {
    setFile(f);
    setSheetIdx(0);
    setPreview([]);
  }

  function toColumns() {
    if (!sheet) return;
    const m = autoMapDetailed(sheet.headers, cols, aliasMap(aliases, kind));
    setMatches(m);
    setMapping(Object.fromEntries(sheet.headers.map((h) => [h, m[h].key])));
    setError('');
    setStep(2);
  }

  async function run<T>(fn: () => Promise<T>): Promise<T | undefined> {
    setBusy(true);
    setError('');
    try {
      return await fn();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Ocorreu um erro. Tente de novo.');
      return undefined;
    } finally {
      setBusy(false);
    }
  }

  async function simulate() {
    if (!sheet) return;
    const rows = applyMapping(sheet.rows, mapping);
    const res = await run(() => importPreview(kind, rows, list));
    if (!res) return;
    setPreview(toSheetLines(res, sheet.rows.map((r) => r.rowNo)));
    setStep(3);
  }

  async function save(excludeErrors: boolean) {
    if (!sheet) return;
    const keep = sheet.rows.filter((_, i) => !excludeErrors || preview[i]?.status !== 'erro');
    const res = await run(() => importCommit(kind, applyMapping(keep, mapping), list));
    if (!res) return;
    setResult({ ...res, excluded: sheet.rows.length - keep.length });
    setStep(4);
    router.refresh(); // the history below picks up the new import
  }

  function restart() {
    chooseFile(null);
    setGroupList(null);
    setResult(null);
    setError('');
    setStep(1);
  }

  return (
    <>
      <ol className={s.steps} aria-label="Passos da importação">
        {STEPS.map((label, i) => (
          <li key={label} aria-current={step === i + 1 ? 'step' : undefined}>{i + 1}. {label}</li>
        ))}
      </ol>
      {error && <p className="error" role="alert">{error}</p>}
      {step === 1 && (
        <Ficheiro
          kind={kind} setKind={(k) => { setKind(k); setPreview([]); }} columns={cols} aliasRows={aliases}
          file={file} setFile={chooseFile} sheetIdx={sheetIdx} setSheetIdx={setSheetIdx}
          groupList={groupList} setGroupList={setGroupList} athleteColumns={columns.athletes}
          onNext={toColumns} setError={setError}
        />
      )}
      {step === 2 && sheet && (
        <Colunas
          kind={kind} sheet={sheet} columns={cols} matches={matches} mapping={mapping} setMapping={setMapping}
          groupMode={groupMode} hasGroupList={!!list} busy={busy}
          onBack={() => setStep(1)} onNext={simulate}
        />
      )}
      {step === 3 && sheet && (
        <Previsao
          kind={kind} preview={preview} rows={applyMapping(sheet.rows, mapping)} groups={groups} busy={busy}
          onBack={() => setStep(2)} onReload={() => { chooseFile(null); setStep(1); }} onSave={save}
        />
      )}
      {step === 4 && result && (
        <Concluido kind={kind} result={result} fileName={file?.name ?? ''} adminName={adminName} onRestart={restart} />
      )}
    </>
  );
}
