'use server';
// Coach accounts go through the admin-users Edge Function with the admin's own session (never a service key);
// groups and age rules are written directly, guarded by RLS (admin + aal2).
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { createServerClient } from '@/lib/supabase/server';
import { generateTempPassword } from '@/lib/temp-password';
import { validateAges } from './ages';

export type ActionResult = { ok: true; password?: string } | { ok: false; error: string };

const PATH = '/treinadores';
const isUuid = (v: unknown): v is string => typeof v === 'string' && /^[0-9a-f-]{36}$/i.test(v);
const fail = (error: string): ActionResult => ({ ok: false, error });
const GENERIC = 'Não foi possível concluir. Tente de novo.';

// A session that expired while the page was open goes back through sign-in and returns here.
async function adminClient() {
  const sb = await createServerClient();
  const { data: { user } } = await sb.auth.getUser();
  if (!user) redirect(`/entrar?voltar=${PATH}`);
  const { data: aal } = await sb.auth.mfa.getAuthenticatorAssuranceLevel();
  if (aal?.currentLevel !== 'aal2') redirect(`/entrar/totp?voltar=${PATH}`);
  return sb;
}

type Sb = Awaited<ReturnType<typeof adminClient>>;

async function adminUsers(sb: Sb, body: Record<string, unknown>): Promise<string | null> {
  const { error } = await sb.functions.invoke('admin-users', { body });
  if (!error) return null;
  const ctx = (error as { context?: unknown }).context;
  let message = '';
  if (ctx instanceof Response) {
    if (ctx.status === 403) return 'Sem permissão. Entre de novo no painel.';
    message = await ctx.json().then((j: { error?: string }) => j.error ?? '', () => '');
  }
  if (/already (been )?registered|already exists/i.test(message)) return 'Já existe uma conta com este email.';
  return message || GENERIC;
}

export async function createCoach(form: FormData): Promise<ActionResult> {
  const fullName = String(form.get('full_name') ?? '').trim();
  const email = String(form.get('email') ?? '').trim().toLowerCase();
  const role = String(form.get('role') ?? 'coach');
  const groupIds = form.getAll('group_ids').map(String);
  if (!fullName) return fail('Indique o nome.');
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return fail('Indique um email válido.');
  if (role !== 'coach' && role !== 'admin') return fail('Papel inválido.');
  if (!groupIds.every(isUuid)) return fail('Grupos inválidos.');
  const sb = await adminClient();
  const password = generateTempPassword();
  const err = await adminUsers(sb, {
    action: 'create', email, full_name: fullName, role,
    group_ids: role === 'coach' ? groupIds : [], temp_password: password,
  });
  if (err) return fail(err);
  revalidatePath(PATH);
  return { ok: true, password };
}

export async function resetCoachPassword(userId: string): Promise<ActionResult> {
  if (!isUuid(userId)) return fail('Conta inválida.');
  const sb = await adminClient();
  const password = generateTempPassword();
  const err = await adminUsers(sb, { action: 'reset_password', user_id: userId, temp_password: password });
  if (err) return fail(err);
  revalidatePath(PATH);
  return { ok: true, password };
}

export async function setCoachActive(userId: string, active: boolean): Promise<ActionResult> {
  if (!isUuid(userId)) return fail('Conta inválida.');
  const sb = await adminClient();
  const err = await adminUsers(sb, { action: active ? 'enable' : 'disable', user_id: userId });
  if (err) return fail(err);
  revalidatePath(PATH);
  return { ok: true };
}

export async function setCoachGroups(userId: string, groupIds: string[]): Promise<ActionResult> {
  if (!isUuid(userId) || !groupIds.every(isUuid)) return fail('Dados inválidos.');
  const sb = await adminClient();
  let del = sb.from('coach_groups').delete().eq('coach_id', userId);
  if (groupIds.length) del = del.not('group_id', 'in', `(${groupIds.join(',')})`);
  const { error: de } = await del;
  if (de) return fail(GENERIC);
  if (groupIds.length) {
    const { error: ie } = await sb.from('coach_groups')
      .upsert(groupIds.map((g) => ({ coach_id: userId, group_id: g })), { onConflict: 'coach_id,group_id', ignoreDuplicates: true });
    if (ie) return fail(GENERIC);
  }
  revalidatePath(PATH);
  return { ok: true };
}

export async function saveGroupAges(groupId: string, min: string, max: string): Promise<ActionResult> {
  if (!isUuid(groupId)) return fail('Grupo inválido.');
  const v = validateAges(min, max);
  if ('error' in v) return fail(v.error);
  const sb = await adminClient();
  const { error } = v.range === null
    ? await sb.from('group_age_rules').delete().eq('group_id', groupId)
    : await sb.from('group_age_rules').upsert({ group_id: groupId, ages: v.range }, { onConflict: 'group_id' });
  if (error?.code === '23P01') return fail('Estas idades sobrepõem-se às de outro grupo.');
  if (error) return fail(GENERIC);
  revalidatePath(PATH);
  return { ok: true };
}

export async function createGroup(name: string): Promise<ActionResult> {
  const n = name.trim();
  if (!n) return fail('Indique o nome do grupo.');
  const sb = await adminClient();
  const { data: last } = await sb.from('groups').select('sort_order')
    .not('sort_order', 'is', null).order('sort_order', { ascending: false }).limit(1).maybeSingle();
  const { error } = await sb.from('groups').insert({ name: n, sort_order: (last?.sort_order ?? 0) + 1 });
  if (error?.code === '23505') return fail('Já existe um grupo com este nome.');
  if (error) return fail(GENERIC);
  revalidatePath(PATH);
  return { ok: true };
}
