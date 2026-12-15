import Link from 'next/link';
import { Card } from '@/components/ui/Card';
import { getAdminContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { SeasonChange } from './SeasonChange';
import type { PreviewRow } from './plan';
import s from './mudancas.module.css';

type SP = Record<string, string | string[] | undefined>;

export default async function MudancasGrupoPage({ searchParams }: { searchParams: Promise<SP> }) {
  await getAdminContext();
  const sp = await searchParams;
  const wanted = Array.isArray(sp.epoca) ? sp.epoca[0] : sp.epoca;
  const sb = await createServerClient();
  const [clubRes, seasonsRes] = await Promise.all([
    sb.from('club_settings').select('group_mode').single(),
    sb.from('seasons').select('id, name, reference_year, applied_at').order('reference_year', { ascending: false }),
  ]);
  const seasons = seasonsRes.data ?? [];
  const season = seasons.find((x) => x.id === wanted) ?? seasons[0];
  const title = season ? `Mudanças de grupo · época ${season.name}` : 'Mudanças de grupo';

  if (clubRes.data?.group_mode !== 'by_group') {
    return (
      <>
        <h1>{title}</h1>
        <div className={s.notice} role="note">
          <b>Indisponível no modo aberto.</b> O clube usa o modo de grupos <b>aberto (open)</b>: os grupos são etiquetas
          e não há mudanças de época nem exceções. Pode ser ativado em <Link href="/definicoes">Definições do clube</Link>.
        </div>
      </>
    );
  }

  if (!season) {
    return (<><h1>{title}</h1><p className="muted">Ainda não há épocas configuradas.</p></>);
  }

  const [previewRes, groupsRes] = await Promise.all([
    sb.rpc('season_change_preview', { p_season: season.id }),
    sb.from('groups').select('id, name'),
  ]);
  const rows = ((previewRes.data ?? []) as PreviewRow[])
    .sort((a, b) => a.athlete_name.localeCompare(b.athlete_name, 'pt'));
  const groupNames = Object.fromEntries((groupsRes.data ?? []).map((g) => [g.id as string, g.name as string]));

  return (
    <>
      <h1>{title}</h1>
      {seasons.length > 1 && (
        <Card>
          <form className="filters" method="get" action="/mudancas-grupo">
            <label>Época
              <select name="epoca" defaultValue={season.id}>
                {seasons.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
              </select>
            </label>
            <button className="btn" type="submit">Ver</button>
          </form>
        </Card>
      )}
      <p>Propostas pelas regras de idade (idade a 31/12/{season.reference_year}). Nada muda antes de confirmar.
        {season.applied_at ? ' Esta época já foi aplicada; pode voltar a aplicar para os atletas que faltam.' : ''}</p>
      {previewRes.error ? (
        <p className="error">Não foi possível calcular as mudanças: {previewRes.error.message}</p>
      ) : (
        <SeasonChange key={season.id} seasonId={season.id} rows={rows} groupNames={groupNames} />
      )}
    </>
  );
}
