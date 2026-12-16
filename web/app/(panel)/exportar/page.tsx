import { Card } from '@/components/ui/Card';
import { ptDateTime } from '@/lib/format';
import { getAdminContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { ExportButtons } from './ExportButtons';
import { humanSize, nextWeeklyDump } from './weekly';

const KEEP = 12;

export default async function ExportarPage() {
  await getAdminContext();
  const sb = await createServerClient();
  const { data: files, error } = await sb.storage.from('exports')
    .list('weekly', { limit: 100, sortBy: { column: 'name', order: 'desc' } });
  const dumps = (files ?? []).filter((f) => f.name.endsWith('.xlsx'));
  const last = dumps.map((f) => f.created_at).filter(Boolean).sort().at(-1);

  return (
    <>
      <h1>Exportar e cópias</h1>

      <Card>
        <h2>Exportar agora</h2>
        <p>Um ficheiro Excel com todas as folhas: Atletas, Grupos, Treinadores, Exceções, Presenças, Resultados, Testes,
          Resultados de testes, Avaliações, Medições (dados biométricos), Info.</p>
        <ExportButtons />
        <p className="muted">A exportação para Excel é gratuita em todas as edições. O modelo de importação tem as mesmas colunas, sem dados.</p>
      </Card>

      <Card>
        <h2>Cópia semanal automática</h2>
        <p>
          Domingos às 22:00 UTC · guardadas as últimas {KEEP} · próxima: {ptDateTime(nextWeeklyDump())}
          {last ? <> · última: {ptDateTime(last)}</> : null}
        </p>
        <p className="muted">Nenhum email é enviado; o administrador descarrega aqui. Cada link de descarga é válido 60 segundos.</p>
      </Card>

      <h2>Cópias guardadas</h2>
      {error && <p className="error">Não foi possível listar as cópias. Recarregue a página.</p>}
      {dumps.length === 0 ? (
        <p className="muted">Ainda não há cópias semanais.</p>
      ) : (
        <table>
          <thead><tr><th>Data</th><th>Ficheiro</th><th>Tipo</th><th>Tamanho</th><th></th></tr></thead>
          <tbody>
            {dumps.map((f) => (
              <tr key={f.name}>
                <td>{f.created_at ? ptDateTime(f.created_at) : '—'}</td>
                <td>{f.name}</td>
                <td>Semanal</td>
                <td>{humanSize((f.metadata as { size?: number } | null)?.size)}</td>
                {/* A plain link: the route signs a fresh 60 s URL at click time. */}
                <td><a className="btn" href={`/exportar/copia?nome=${encodeURIComponent(f.name)}`}>Descarregar</a></td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
      <p className="muted">Os ficheiros contêm dados pessoais (incluindo de menores). Guarde-os em local seguro.</p>
    </>
  );
}
