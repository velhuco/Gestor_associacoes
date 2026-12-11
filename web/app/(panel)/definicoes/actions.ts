'use server';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { createServerClient } from '@/lib/supabase/server';

export type FormState = { ok: boolean; message: string } | null;

const MODES = ['open', 'by_group'] as const;
const FORMULAS = ['esquelico', 'perna_altura', 'manual'] as const;
const UUID = /^[0-9a-f-]{36}$/i;

async function client(back: string) {
  const sb = await createServerClient();
  const { data: { user } } = await sb.auth.getUser();
  if (!user) redirect(`/entrar?voltar=${encodeURIComponent(back)}`);
  return sb;
}

export async function saveSettings(_prev: FormState, fd: FormData): Promise<FormState> {
  const sb = await client('/definicoes');
  const clubName = String(fd.get('club_name') ?? '').trim();
  const color = String(fd.get('primary_color') ?? '').trim();
  const mode = String(fd.get('group_mode') ?? '');
  const def = String(fd.get('default_group_id') ?? '');
  const formula = String(fd.get('alavanca_formula') ?? '');

  if (!clubName) return { ok: false, message: 'Indique o nome do clube.' };
  if (clubName.length > 100) return { ok: false, message: 'O nome do clube é demasiado longo.' };
  if (!/^#[0-9a-f]{6}$/i.test(color)) return { ok: false, message: 'Cor inválida (use #rrggbb).' };
  if (!(MODES as readonly string[]).includes(mode)) return { ok: false, message: 'Escolha o modo de grupos.' };
  if (!(FORMULAS as readonly string[]).includes(formula)) return { ok: false, message: 'Escolha a fórmula da Alavanca.' };
  if (def && !UUID.test(def)) return { ok: false, message: 'Grupo predefinido inválido.' };

  const { data: cur } = await sb.from('club_settings')
    .select('club_name, primary_color, group_mode, default_group_id, alavanca_formula').single();
  if (!cur) return { ok: false, message: 'Não foi possível ler as definições. Recarregue a página.' };
  if (cur.group_mode !== mode && fd.get('confirm_mode') !== 'on') {
    return { ok: false, message: 'Confirme a mudança do modo de grupos.' };
  }

  const next = { club_name: clubName, primary_color: color.toLowerCase(), group_mode: mode, default_group_id: def || null, alavanca_formula: formula };
  const changed = Object.fromEntries(Object.entries(next)
    .filter(([k, v]) => (cur as Record<string, unknown>)[k] !== v)
    .map(([k, v]) => [k, [(cur as Record<string, unknown>)[k], v]]));
  if (Object.keys(changed).length === 0) return { ok: true, message: 'Definições guardadas.' };

  const { data, error } = await sb.from('club_settings').update(next).eq('id', true).select('id');
  if (error || !data?.length) return { ok: false, message: 'Não foi possível guardar as definições.' };
  await sb.rpc('log_event', { p_action: 'settings', p_details: changed });
  revalidatePath('/', 'layout');
  return { ok: true, message: 'Definições guardadas.' };
}

export async function saveAgeRules(_prev: FormState, fd: FormData): Promise<FormState> {
  const sb = await client('/definicoes');
  const rules: { group_id: string; min: number; max: number }[] = [];
  for (const id of fd.getAll('group_id').map(String)) {
    if (!UUID.test(id)) continue;
    const lo = String(fd.get(`min_${id}`) ?? '').trim();
    const hi = String(fd.get(`max_${id}`) ?? '').trim();
    if (!lo && !hi) continue; // no rule for this group
    const min = Number(lo), max = Number(hi);
    if (!lo || !hi || !Number.isInteger(min) || !Number.isInteger(max) || min < 0 || max < min) {
      return { ok: false, message: 'Cada grupo precisa de idade mínima e máxima (máxima ≥ mínima), ou nenhuma.' };
    }
    rules.push({ group_id: id, min, max });
  }
  const { error } = await sb.rpc('set_age_rules', { p_rules: rules });
  if (error) {
    return { ok: false, message: error.code === '23P01' ? 'As idades de dois grupos sobrepõem-se.' : 'Não foi possível guardar as regras de idade.' };
  }
  revalidatePath('/definicoes');
  return { ok: true, message: 'Regras de idade guardadas.' };
}
