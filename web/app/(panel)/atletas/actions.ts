'use server';

import { revalidatePath } from 'next/cache';
import { getAdminContext } from '@/lib/auth';
import { type AthletePatch, splitPatch, validatePatch } from '@/lib/athlete-patch';
import { createServerClient } from '@/lib/supabase/server';

export type Result = { ok: true } | { ok: false; error: string };

const STALE = 'Esta ficha foi alterada por outra pessoa. Recarregue.';
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function dbError(e: { code?: string; message?: string } | null, fallback: string): string {
  if (!e) return fallback;
  if (e.code === '23514' && e.message?.includes('athletes_school_needs_group')) return 'Um atleta da escola precisa de um grupo.';
  if (e.code === '23505' && e.message?.includes('ftp_licence')) return 'Esta licença FTP já pertence a outro atleta.';
  if (e.code === '42501') return 'Sem permissão para esta alteração.';
  return fallback;
}

function touched(id?: string) {
  revalidatePath('/atletas');
  if (id) revalidatePath(`/atletas/${id}`);
}

/**
 * Saves the changed columns if nobody else saved the record since it was loaded (`updated_at` unchanged).
 * A private-only change still updates the athletes row, so the stale check and updated_at cover it too
 * (the row trigger sets updated_at to now() whatever is sent).
 */
export async function saveAthlete(id: string, patch: AthletePatch, expectedUpdatedAt: string): Promise<Result> {
  await getAdminContext();
  if (!UUID.test(id)) return { ok: false, error: 'Atleta desconhecido.' };
  const invalid = validatePatch(patch);
  if (invalid) return { ok: false, error: invalid };
  const { athlete, priv } = splitPatch(patch);
  const sb = await createServerClient();
  const body = Object.keys(athlete).length ? athlete : { updated_at: expectedUpdatedAt };
  const { data, error } = await sb.from('athletes').update(body).eq('id', id).eq('updated_at', expectedUpdatedAt).select('id');
  if (error) return { ok: false, error: dbError(error, 'Não foi possível guardar. Tente de novo.') };
  if (!data?.length) {
    const { data: cur } = await sb.from('athletes').select('updated_at').eq('id', id).maybeSingle();
    return { ok: false, error: cur && cur.updated_at !== expectedUpdatedAt ? STALE : 'Sem permissão para alterar esta ficha.' };
  }
  if (Object.keys(priv).length) {
    const { error: pe } = await sb.from('athlete_private').upsert({ athlete_id: id, ...priv }, { onConflict: 'athlete_id' });
    if (pe) return { ok: false, error: dbError(pe, 'Os dados privados não foram guardados. Tente de novo.') };
  }
  touched(id);
  return { ok: true };
}

/**
 * Medical notes go through get_medical_notes(), which logs only cross-group reads; an admin is never
 * "cross-group", so the panel logs every read itself (medical data is special-category under GDPR).
 */
export async function revealMedicalNotes(id: string): Promise<{ ok: true; notes: string | null } | { ok: false; error: string }> {
  await getAdminContext();
  if (!UUID.test(id)) return { ok: false, error: 'Atleta desconhecido.' };
  const sb = await createServerClient();
  const { data, error } = await sb.rpc('get_medical_notes', { p_athlete: id });
  if (error) return { ok: false, error: 'Não foi possível abrir as notas médicas.' };
  const { error: le } = await sb.rpc('log_event', { p_action: 'medical_read', p_details: { athlete_id: id, via: 'web' } });
  if (le) return { ok: false, error: 'Não foi possível registar a consulta; as notas não foram mostradas.' };
  return { ok: true, notes: (data as string | null) ?? null };
}
