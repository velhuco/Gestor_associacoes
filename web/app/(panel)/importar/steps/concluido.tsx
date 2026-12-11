'use client';
import Link from 'next/link';
import type { ImportKind } from '@/lib/import/kinds';
import type { CommitResult } from '@/lib/import/rpc';
import s from '../page.module.css';

type Props = {
  kind: ImportKind;
  result: CommitResult & { excluded: number };
  fileName: string;
  adminName: string;
  onRestart: () => void;
};

const NEXT: Partial<Record<ImportKind, string>> = {
  athletes: 'Próximo passo sugerido: importar a assiduidade histórica.',
  attendance: 'Próximo passo sugerido: importar os resultados de provas.',
};

export function Concluido({ kind, result, fileName, adminName, onRestart }: Props) {
  const athletes = kind === 'athletes';
  return (
    <div className="card">
      <h2 style={{ marginTop: 0 }}>Importação concluída</h2>
      <dl className={s.kv} data-testid="import-summary">
        <dt>{athletes ? 'Novos atletas' : 'Linhas gravadas'}</dt><dd>{result.inserted}</dd>
        {athletes && <><dt>Atualizados</dt><dd>{result.updated ?? 0}</dd></>}
        {result.tests_created !== undefined && <><dt>Testes novos</dt><dd>{result.tests_created}</dd></>}
        {result.sessions_created !== undefined && <><dt>Treinos criados</dt><dd>{result.sessions_created}</dd></>}
        <dt>Linhas excluídas</dt><dd>{result.excluded}</dd>
        <dt>Ficheiro</dt><dd>{fileName}</dd>
        <dt>Feita por</dt><dd>{adminName}</dd>
      </dl>
      <p className="muted">Registada no registo de alterações. {NEXT[kind] ?? ''}</p>
      <div className={s.actions}>
        <button className="btn primary" type="button" onClick={onRestart}>Importar outro ficheiro</button>
        <Link className="btn" href="/atletas">Ver atletas</Link>
        <Link className="btn" href="/registo">Ver no registo</Link>
      </div>
    </div>
  );
}
