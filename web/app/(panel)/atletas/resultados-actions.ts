'use server';

// Race results (Cronometragem), test results and coach assessments (Testes), typed in the panel.
// Admins and coaches; RLS (rr_write, tr_write, as_write) decides which athletes each one can change,
// and every change goes to the audit log (audit_row triggers).
import { revalidatePath } from 'next/cache';
import type { TestUnit } from '@/lib/athlete-format';
import { getStaffContext } from '@/lib/auth';
import { lisbonToday } from '@/lib/measurement';
import { type RaceInput, validateAssessment, validateRace, validateTestResult } from '@/lib/results';
import { createServerClient } from '@/lib/supabase/server';

export type FormResult = { ok: true } | { ok: false; errors: Record<string, string> };
export type DeleteResult = { ok: true } | { ok: false; error: string };
export type ResultKind = 'prova' | 'teste' | 'avaliacao';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const TABLE: Record<ResultKind, string> = { prova: 'race_results', teste: 'test_results', avaliacao: 'assessments' };
const NAME: Record<ResultKind, string> = { prova: 'O resultado', teste: 'O resultado', avaliacao: 'A avaliação' };

const ids = (athleteId: string, id: string | null) => UUID.test(athleteId) && (id === null || UUID.test(id));
const denied = (e: { code?: string } | null, fallback: string) => (e?.code === '42501' ? 'Sem permissão para esta alteração.' : fallback);

async function write(kind: ResultKind, athleteId: string, id: string | null, values: Record<string, unknown>): Promise<FormResult> {
  const sb = await createServerClient();
  const table = sb.from(TABLE[kind]);
  const { data, error } = id === null
    ? await table.insert({ athlete_id: athleteId, ...values }).select('id')
    : await table.update(values).eq('id', id).eq('athlete_id', athleteId).select('id');
  if (error) return { ok: false, errors: { form: denied(error, 'Não foi possível guardar. Tente de novo.') } };
  if (!data?.length) return { ok: false, errors: { form: `${NAME[kind]} não foi encontrado (pode ter sido apagado) ou não tem permissão.` } };
  revalidatePath(`/atletas/${athleteId}`);
  return { ok: true };
}

/** "+ Novo resultado" (id null) or "Corrigir" in Cronometragem. */
export async function saveRace(athleteId: string, id: string | null, input: RaceInput, notes: string): Promise<FormResult> {
  await getStaffContext();
  if (!ids(athleteId, id)) return { ok: false, errors: { form: 'Resultado desconhecido.' } };
  const { errors, row } = validateRace(input, lisbonToday());
  if (Object.keys(errors).length) return { ok: false, errors };
  return write('prova', athleteId, id, { ...row, notes: notes.trim() || null });
}

/** "+ Novo resultado" or "Corrigir" in Testes: the value is read in the unit of the chosen test. */
export async function saveTestResult(athleteId: string, id: string | null, input: { testId: string; date: string; value: string }, notes: string): Promise<FormResult> {
  await getStaffContext();
  if (!ids(athleteId, id) || (input.testId && !UUID.test(input.testId))) return { ok: false, errors: { form: 'Resultado desconhecido.' } };
  const sb = await createServerClient();
  const { data: test } = input.testId ? await sb.from('tests').select('unit').eq('id', input.testId).maybeSingle() : { data: null };
  if (input.testId && !test) return { ok: false, errors: { testId: 'Teste desconhecido.' } };
  const { errors, value } = validateTestResult(input, (test?.unit ?? 'time') as TestUnit, lisbonToday());
  if (Object.keys(errors).length) return { ok: false, errors };
  return write('teste', athleteId, id, { test_id: input.testId, date: input.date, value, notes: notes.trim() || null });
}

/** "+ Nova avaliação" or "Corrigir" in Testes. */
export async function saveAssessment(athleteId: string, id: string | null, input: { date: string; segment: string; score: number }, comment: string): Promise<FormResult> {
  await getStaffContext();
  if (!ids(athleteId, id)) return { ok: false, errors: { form: 'Avaliação desconhecida.' } };
  const { errors } = validateAssessment(input, lisbonToday());
  if (Object.keys(errors).length) return { ok: false, errors };
  return write('avaliacao', athleteId, id, { date: input.date, segment: input.segment, score: input.score, comment: comment.trim() || null });
}

export async function deleteResult(kind: ResultKind, athleteId: string, id: string): Promise<DeleteResult> {
  await getStaffContext();
  if (!(kind in TABLE) || !ids(athleteId, id)) return { ok: false, error: 'Registo desconhecido.' };
  const sb = await createServerClient();
  const { data, error } = await sb.from(TABLE[kind]).delete().eq('id', id).eq('athlete_id', athleteId).select('id');
  if (error) return { ok: false, error: denied(error, 'Não foi possível eliminar. Tente de novo.') };
  if (!data?.length) return { ok: false, error: `${NAME[kind]} não foi encontrado (pode já ter sido apagado) ou não tem permissão.` };
  revalidatePath(`/atletas/${athleteId}`);
  return { ok: true };
}
