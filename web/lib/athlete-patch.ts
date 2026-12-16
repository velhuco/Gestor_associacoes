// Turns the edit form into the smallest patch (only changed columns), validates it and splits it per table.
import { FIELD_BY_KEY, FIELDS, type Field } from './athlete-fields';

export type PatchValue = string | boolean | null;
/** Column → new value. Keys are athletes or athlete_private columns from FIELDS; nothing else is accepted. */
export type AthletePatch = Record<string, PatchValue>;

const DATE = /^\d{4}-\d{2}-\d{2}$/;

function normalise(f: Field, raw: unknown): PatchValue {
  if (raw === undefined || raw === null) return f.type === 'bool' ? false : null;
  if (f.type === 'bool') return raw === true || raw === 'true' || raw === 'on';
  if (f.type === 'optbool') {
    if (raw === true || raw === 'true') return true;
    if (raw === false || raw === 'false') return false;
    return null;
  }
  const s = String(raw).trim();
  return s === '' ? null : s;
}

/** The form's values (strings) compared with the stored row; returns only the columns that changed. */
export function buildPatch(original: Record<string, unknown>, form: Record<string, string>): AthletePatch {
  const patch: AthletePatch = {};
  for (const f of FIELDS) {
    if (!(f.key in form)) continue; // fields the form did not show are left alone
    const next = normalise(f, form[f.key]);
    const prev = normalise(f, original[f.key]);
    if (next !== prev) patch[f.key] = next;
  }
  return patch;
}

/** First problem with the patch in pt-PT, or null when it can be saved. Unknown keys are refused. */
export function validatePatch(patch: AthletePatch): string | null {
  for (const [key, v] of Object.entries(patch)) {
    const f = FIELD_BY_KEY.get(key);
    if (!f) return `Campo desconhecido: ${key}`;
    if (f.required && (v === null || v === '')) return `${f.label} é obrigatório.`;
    if (v === null) continue;
    if ((f.type === 'bool' || f.type === 'optbool') !== (typeof v === 'boolean')) return `Valor inválido em ${f.label}.`;
    if (f.type === 'date' && (typeof v !== 'string' || !DATE.test(v) || Number.isNaN(Date.parse(`${v}T00:00:00Z`)))) {
      return `Data inválida em ${f.label}.`;
    }
    if (f.type === 'select' && !f.options!.some((o) => o.value === v)) return `Valor inválido em ${f.label}.`;
    if (key === 'postal_code' && !/^\d{4}(-\d{3})?$/.test(String(v))) return 'Código postal inválido (use 0000-000).';
    if ((key === 'email' || key === 'guardian_email') && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(String(v))) {
      return `${f.label} inválido.`;
    }
  }
  return null;
}

export function splitPatch(patch: AthletePatch): { athlete: AthletePatch; priv: AthletePatch } {
  const athlete: AthletePatch = {}, priv: AthletePatch = {};
  for (const [k, v] of Object.entries(patch)) {
    if (FIELD_BY_KEY.get(k)?.table === 'private') priv[k] = v;
    else athlete[k] = v;
  }
  return { athlete, priv };
}
