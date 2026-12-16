'use server';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { createServerClient } from '@/lib/supabase/server';

const UUID = /^[0-9a-f-]{36}$/i;

export type ApplyInput = {
  seasonId: string;
  moves: { athlete_id: string; group_id: string }[];
  newExceptions: { athlete_id: string; kind: 'keep'; reason: string }[];
  endExceptions: string[];
};
export type ApplyResult = { ok: true; moved: number } | { ok: false; message: string };

export async function applySeasonChange(input: ApplyInput): Promise<ApplyResult> {
  const sb = await createServerClient();
  const { data: { user } } = await sb.auth.getUser();
  if (!user) redirect('/entrar?voltar=/mudancas-grupo');

  const valid = UUID.test(input.seasonId)
    && input.moves.every((m) => UUID.test(m.athlete_id) && UUID.test(m.group_id))
    && input.newExceptions.every((e) => UUID.test(e.athlete_id) && e.kind === 'keep' && e.reason.trim().length > 0)
    && input.endExceptions.every((id) => UUID.test(id));
  if (!valid) return { ok: false, message: 'Pedido inválido. Recarregue a página.' };

  // Moves and new exceptions go in one transaction (apply_season_change).
  const { data, error } = await sb.rpc('apply_season_change', {
    p_season: input.seasonId, p_moves: input.moves, p_new_exceptions: input.newExceptions,
  });
  if (error) return { ok: false, message: `Não foi possível aplicar: ${error.message}` };
  // Last season's exceptions that the admin chose to end (athlete moved by age after all).
  if (input.endExceptions.length) {
    await sb.from('group_exceptions').update({ active: false }).in('id', input.endExceptions);
  }
  revalidatePath('/mudancas-grupo');
  return { ok: true, moved: Number(data ?? 0) };
}
