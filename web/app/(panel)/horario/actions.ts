'use server';
import { revalidatePath } from 'next/cache';
import { getAdminContext } from '@/lib/auth';
import { lisbonToday } from '@/lib/format';
import { addDays, END_BEFORE_START, lisbonToUtc, parseSlotInput, SEGMENT_KEYS, slotDuration, type SlotInput } from '@/lib/slots';
import { createServerClient } from '@/lib/supabase/server';

export type ActionResult = { ok: boolean; message: string } | null;

const FAILED = 'Não foi possível guardar. Tente novamente.';
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const AHEAD_DAYS = 14; // same window as the nightly job

function str(fd: FormData, k: string): string {
  return String(fd.get(k) ?? '').trim();
}

// Future sessions of a slot that nobody has touched (not cancelled, no attendance) follow the timetable;
// past ones, cancelled ones and ones with attendance stay as they are.
async function dropUntouchedFutureSessions(sb: Awaited<ReturnType<typeof createServerClient>>, slotId: string) {
  const { data: future, error } = await sb.from('sessions').select('id')
    .eq('slot_id', slotId).eq('cancelled', false).gt('starts_at', new Date().toISOString());
  if (error) return error;
  const ids = (future ?? []).map((s) => s.id as string);
  if (ids.length === 0) return null;
  const { data: marked, error: e2 } = await sb.from('attendance').select('session_id').in('session_id', ids);
  if (e2) return e2;
  const keep = new Set((marked ?? []).map((a) => a.session_id as string));
  const drop = ids.filter((id) => !keep.has(id));
  if (drop.length === 0) return null;
  const { error: e3 } = await sb.from('sessions').delete().in('id', drop);
  return e3;
}

export async function saveSlot(slot: SlotInput): Promise<ActionResult> {
  await getAdminContext();
  const parsed = parseSlotInput(slot);
  if (!parsed.ok) return { ok: false, message: parsed.error };
  const sb = await createServerClient();
  if (!slot.id) {
    const { error } = await sb.from('training_slots').insert(parsed.value);
    revalidatePath('/horario');
    return error
      ? { ok: false, message: FAILED }
      : { ok: true, message: 'Treino semanal guardado. Os treinos são criados esta noite, ou já com “Gerar treinos”.' };
  }
  const { data: updated, error } = await sb.from('training_slots').update(parsed.value).eq('id', slot.id).select('active').single();
  if (error) return { ok: false, message: FAILED };
  if (await dropUntouchedFutureSessions(sb, slot.id)) return { ok: false, message: FAILED };
  if (updated.active) {
    const today = lisbonToday();
    await sb.rpc('generate_sessions', { p_from: today, p_to: addDays(today, AHEAD_DAYS) });
  }
  revalidatePath('/horario');
  return { ok: true, message: 'Treino semanal guardado.' };
}

export async function setSlotActive(id: string, active: boolean): Promise<ActionResult> {
  await getAdminContext();
  const sb = await createServerClient();
  const { error } = await sb.from('training_slots').update({ active }).eq('id', id);
  if (error) return { ok: false, message: FAILED };
  if (!active && await dropUntouchedFutureSessions(sb, id)) return { ok: false, message: FAILED };
  revalidatePath('/horario');
  return { ok: true, message: active ? 'Treino semanal reativado.' : 'Treino semanal desativado. Os treinos futuros ainda não marcados foram retirados.' };
}

export async function generateSessions(from: string, to: string): Promise<ActionResult> {
  await getAdminContext();
  if (!DATE.test(from) || !DATE.test(to) || to < from || to > addDays(from, 92)) {
    return { ok: false, message: 'Intervalo inválido (até 92 dias).' };
  }
  const sb = await createServerClient();
  const { data, error } = await sb.rpc('generate_sessions', { p_from: from, p_to: to });
  if (error) return { ok: false, message: 'Não foi possível gerar os treinos.' };
  revalidatePath('/horario');
  const n = Number(data ?? 0);
  return { ok: true, message: n === 1 ? '1 treino criado.' : `${n} treinos criados.` };
}

export async function cancelSession(id: string, reason: string): Promise<ActionResult> {
  await getAdminContext();
  const notes = reason.trim();
  if (!notes) return { ok: false, message: 'Indique o motivo do cancelamento.' };
  const sb = await createServerClient();
  const { error } = await sb.from('sessions').update({ cancelled: true, notes }).eq('id', id);
  if (error) return { ok: false, message: FAILED };
  revalidatePath('/horario');
  return { ok: true, message: 'Treino cancelado.' };
}

export type ExtraSessionInput = {
  group_id: string; date: string; start: string; end: string; segment: string; location?: string; notes?: string;
};

export async function addExtraSession(input: ExtraSessionInput): Promise<ActionResult> {
  await getAdminContext();
  if (!input.group_id) return { ok: false, message: 'Escolha o grupo.' };
  if (!DATE.test(input.date)) return { ok: false, message: 'Indique a data.' };
  const duration = slotDuration(input.start, input.end);
  if (duration === null) return { ok: false, message: END_BEFORE_START };
  if (!SEGMENT_KEYS.includes(input.segment as never)) return { ok: false, message: 'Escolha o segmento.' };
  const sb = await createServerClient();
  const { error } = await sb.from('sessions').insert({
    group_id: input.group_id, starts_at: lisbonToUtc(input.date, input.start), duration_minutes: duration,
    segment: input.segment, location: input.location?.trim() || null, notes: input.notes?.trim() || null,
  });
  if (error) return { ok: false, message: FAILED };
  revalidatePath('/horario');
  return { ok: true, message: 'Treino extra criado.' };
}

// Form adapters for useActionState.
export async function saveSlotForm(_prev: ActionResult, fd: FormData): Promise<ActionResult> {
  return saveSlot({
    id: str(fd, 'id') || undefined, group_id: str(fd, 'group_id'), weekday: str(fd, 'weekday'),
    start: str(fd, 'start'), end: str(fd, 'end'), segment: str(fd, 'segment'), location: str(fd, 'location'),
    valid_from: str(fd, 'valid_from'), valid_to: str(fd, 'valid_to'),
  });
}

export async function toggleSlotForm(_prev: ActionResult, fd: FormData): Promise<ActionResult> {
  return setSlotActive(str(fd, 'id'), str(fd, 'active') === 'true');
}

export async function generateForm(_prev: ActionResult, fd: FormData): Promise<ActionResult> {
  return generateSessions(str(fd, 'from'), str(fd, 'to'));
}

export async function cancelSessionForm(_prev: ActionResult, fd: FormData): Promise<ActionResult> {
  return cancelSession(str(fd, 'id'), str(fd, 'reason'));
}

export async function addExtraSessionForm(_prev: ActionResult, fd: FormData): Promise<ActionResult> {
  return addExtraSession({
    group_id: str(fd, 'group_id'), date: str(fd, 'date'), start: str(fd, 'start'), end: str(fd, 'end'),
    segment: str(fd, 'segment'), location: str(fd, 'location'), notes: str(fd, 'notes'),
  });
}
