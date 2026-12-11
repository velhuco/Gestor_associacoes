'use client';
import { useState } from 'react';
import { downloadExport, type ExportScope } from '@/lib/excel';

export function ExportButtons() {
  const [busy, setBusy] = useState<ExportScope | null>(null);
  const [error, setError] = useState('');

  async function run(scope: ExportScope) {
    setBusy(scope);
    setError('');
    try {
      await downloadExport(scope);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Não foi possível gerar o ficheiro.');
    } finally {
      setBusy(null);
    }
  }

  return (
    <>
      <div className="row">
        <button type="button" className="btn primary" disabled={busy !== null} onClick={() => run('all')}>
          {busy === 'all' ? 'A gerar…' : 'Exportar tudo'}
        </button>
        <button type="button" className="btn" disabled={busy !== null} onClick={() => run('template')}>
          {busy === 'template' ? 'A gerar…' : 'Modelo de importação'}
        </button>
      </div>
      {error && <p className="error" role="alert">{error}</p>}
    </>
  );
}
