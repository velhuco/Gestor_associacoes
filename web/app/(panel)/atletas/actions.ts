'use server';

import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { getAdminContext, getStaffContext } from '@/lib/auth';
import { type AthletePatch, splitPatch, validatePatch } from '@/lib/athlete-patch';
import { type MeasurementInput, lisbonToday, validateMeasurement } from '@/lib/measurement';
import { createServerClient } from '@/lib/supabase/server';

export type Result = { ok: true } | { ok: false; error: string };

const STALE = 'Esta ficha foi alterada por outra pessoa. Recarregue.';
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function dbError(e: { code?: string; message?: string } | null, fallback: string): string {
  if (!e) return fallback;
  if (e.code === '23514' && e.message?.includes('athletes_school_needs_group')) return 'Um atleta da escola precisa de um grupo. Para pôr um sócio na escola use “Pôr num grupo…”, no cartão Grupo.';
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
  await getStaffContext();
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

/** Medical notes go through get_medical_notes(), which logs every read, admin or coach (migration 20261215000100). */
export async function revealMedicalNotes(id: string): Promise<{ ok: true; notes: string | null } | { ok: false; error: string }> {
  await getStaffContext();
  if (!UUID.test(id)) return { ok: false, error: 'Atleta desconhecido.' };
  const sb = await createServerClient();
  const { data, error } = await sb.rpc('get_medical_notes', { p_athlete: id });
  if (error) return { ok: false, error: 'Não foi possível abrir as notas médicas.' };
  return { ok: true, notes: (data as string | null) ?? null };
}

export async function moveAthlete(id: string, groupId: string, reason: string): Promise<Result> {
  await getAdminContext();
  if (!UUID.test(id) || !UUID.test(groupId)) return { ok: false, error: 'Escolha o novo grupo.' };
  if (!reason.trim()) return { ok: false, error: 'Indique o motivo.' };
  const sb = await createServerClient();
  const { error } = await sb.rpc('move_athlete', { p_athlete: id, p_group: groupId, p_reason: reason.trim() });
  if (error) return { ok: false, error: dbError(error, 'Não foi possível mudar de grupo.') };
  touched(id);
  return { ok: true };
}

export async function anonymiseAthlete(id: string): Promise<Result> {
  await getAdminContext();
  if (!UUID.test(id)) return { ok: false, error: 'Atleta desconhecido.' };
  const sb = await createServerClient();
  const { error } = await sb.rpc('anonymise_athlete', { p_athlete: id });
  if (error) return { ok: false, error: 'Não foi possível anonimizar.' };
  touched(id);
  return { ok: true };
}

/** Bulk "Mudar de grupo…" from the list: one move_athlete per athlete (each one logged with the reason). */
export async function bulkMove(ids: string[], groupId: string, reason: string): Promise<Result> {
  await getAdminContext();
  if (!ids.length || !ids.every((i) => UUID.test(i))) return { ok: false, error: 'Selecione pelo menos um atleta.' };
  if (!UUID.test(groupId)) return { ok: false, error: 'Escolha o novo grupo.' };
  if (!reason.trim()) return { ok: false, error: 'Indique o motivo.' };
  const sb = await createServerClient();
  let failed = 0;
  for (const id of ids) {
    const { error } = await sb.rpc('move_athlete', { p_athlete: id, p_group: groupId, p_reason: reason.trim() });
    if (error) failed += 1;
  }
  touched();
  return failed ? { ok: false, error: `${failed} de ${ids.length} atletas não foram mudados.` } : { ok: true };
}

export async function bulkDeactivate(ids: string[]): Promise<Result> {
  await getAdminContext();
  if (!ids.length || !ids.every((i) => UUID.test(i))) return { ok: false, error: 'Selecione pelo menos um atleta.' };
  const sb = await createServerClient();
  const { error } = await sb.from('athletes').update({ status: 'inactive' }).in('id', ids);
  if (error) return { ok: false, error: dbError(error, 'Não foi possível desativar.') };
  touched();
  return { ok: true };
}

export type CreateState = { error: string | null };

export async function createAthlete(_prev: CreateState, form: FormData): Promise<CreateState> {
  await getAdminContext();
  const text = (k: string) => String(form.get(k) ?? '').trim() || null;
  const inSchool = form.get('in_school') === 'on';
  const row = {
    first_name: text('first_name'),
    last_name: text('last_name'),
    date_of_birth: text('date_of_birth'),
    sex: text('sex'),
    phone: text('phone'),
    in_school: inSchool,
    is_member: form.get('is_member') === 'on',
    group_id: inSchool ? text('group_id') : null,
  };
  if (!row.first_name || !row.last_name) return { error: 'Indique o nome e o apelido.' };
  const invalid = validatePatch({ date_of_birth: row.date_of_birth, sex: row.sex });
  if (invalid) return { error: invalid };
  if (row.group_id && !UUID.test(row.group_id)) return { error: 'Grupo desconhecido.' };
  const sb = await createServerClient();
  const { data, error } = await sb.from('athletes').insert(row).select('id').single();
  if (error || !data) return { error: dbError(error, 'Não foi possível criar a ficha.') };
  touched();
  redirect(`/atletas/${data.id}`);
}

export type MeasurementResult = { ok: true } | { ok: false; errors: Record<string, string> };

/** "+ Nova medição" (id null) or "Corrigir" (id of the measurement) in Dados biométricos:
 *  same checks as the phone app; one measurement per athlete per day. */
export async function saveMeasurement(athleteId: string, id: string | null, m: MeasurementInput, notes: string): Promise<MeasurementResult> {
  await getStaffContext();
  if (!UUID.test(athleteId) || (id !== null && !UUID.test(id))) return { ok: false, errors: { form: 'Medição desconhecida.' } };
  const errors = validateMeasurement(m, lisbonToday());
  if (Object.keys(errors).length) return { ok: false, errors };
  const sb = await createServerClient();
  const values = {
    date: m.date, weight_kg: m.weightKg, height_cm: m.heightCm, sitting_height_cm: m.sittingHeightCm,
    leg_length_cm: m.legLengthCm, alavanca_manual: m.alavancaManual, notes: notes.trim() || null,
  };
  const { data, error } = id === null
    ? await sb.from('body_measurements').insert({ athlete_id: athleteId, ...values }).select('id')
    : await sb.from('body_measurements').update(values).eq('id', id).eq('athlete_id', athleteId).select('id');
  if (error) {
    if (error.code === '23505') return { ok: false, errors: { date: 'Já há uma medição neste dia.' } };
    return { ok: false, errors: { form: dbError(error, 'Não foi possível guardar a medição.') } };
  }
  if (!data?.length) return { ok: false, errors: { form: 'Medição não encontrada (pode ter sido apagada).' } };
  touched(athleteId);
  return { ok: true };
}

export async function deleteMeasurement(athleteId: string, id: string): Promise<Result> {
  await getStaffContext();
  if (!UUID.test(athleteId) || !UUID.test(id)) return { ok: false, error: 'Medição desconhecida.' };
  const sb = await createServerClient();
  const { data, error } = await sb.from('body_measurements').delete().eq('id', id).eq('athlete_id', athleteId).select('id');
  if (error) return { ok: false, error: dbError(error, 'Não foi possível eliminar a medição.') };
  if (!data?.length) return { ok: false, error: 'Medição não encontrada (pode já ter sido apagada).' };
  touched(athleteId);
  return { ok: true };
}
