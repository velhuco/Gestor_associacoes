// Readable pt-PT descriptions of audit_log rows about one athlete (row changes and business events).
import { CONSENT_BY_OPTIONS, FIELD_BY_KEY, fieldLabel, SEX_OPTIONS, STATUS_OPTIONS } from './athlete-fields';
import { ptDate } from './format';

export type AuditEntry = {
  id: number;
  at: string;
  actor: string | null;
  action: string;
  table_name: string | null;
  row_id: string | null;
  details: Record<string, unknown> | null;
};

export type HistoryItem = { title: string; lines: string[] };
export type HistoryContext = {
  groupName: (id: string) => string | undefined;
  /** After anonymisation the old values stay out of sight: only the changed field names are listed. */
  hideValues?: boolean;
};

const IGNORED = new Set(['id', 'athlete_id', 'created_at', 'created_by', 'updated_at', 'updated_by']);
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const OPTION_LABELS: Record<string, { value: string; label: string }[]> = {
  status: STATUS_OPTIONS, sex: SEX_OPTIONS, consent_by: CONSENT_BY_OPTIONS,
};
const FORM_ORDER = [...FIELD_BY_KEY.keys()];

function fmtValue(key: string, v: unknown, ctx: HistoryContext): string {
  if (v === null || v === undefined || v === '') return '—';
  if (typeof v === 'boolean') return v ? 'Sim' : 'Não';
  if (key === 'group_id') return ctx.groupName(String(v)) ?? 'outro grupo';
  const opt = OPTION_LABELS[key]?.find((o) => o.value === v);
  if (opt) return opt.label;
  if (typeof v === 'string' && DATE.test(v)) return ptDate(v);
  return String(v);
}

function diffLines(oldRow: Record<string, unknown> | null, newRow: Record<string, unknown> | null, ctx: HistoryContext): string[] {
  const o = oldRow ?? {}, n = newRow ?? {};
  const keys = [...new Set([...Object.keys(o), ...Object.keys(n)])].filter((k) => !IGNORED.has(k));
  // Keep the form's order so the lines read like the record.
  const order = (k: string) => (FIELD_BY_KEY.has(k) ? FORM_ORDER.indexOf(k) : 1000);
  keys.sort((a, b) => order(a) - order(b));
  const lines: string[] = [];
  for (const k of keys) {
    const before = o[k] ?? null, after = n[k] ?? null;
    if (JSON.stringify(before) === JSON.stringify(after)) continue;
    lines.push(ctx.hideValues ? fieldLabel(k) : `${fieldLabel(k)}: ${fmtValue(k, before, ctx)} → ${fmtValue(k, after, ctx)}`);
  }
  return lines;
}

/** null when the row says nothing worth showing (e.g. an update that only touched updated_at). */
export function describeAudit(e: AuditEntry, ctx: HistoryContext): HistoryItem | null {
  const d = (e.details ?? {}) as Record<string, unknown>;
  switch (e.action) {
    case 'move': {
      const g = typeof d.group_id === 'string' ? ctx.groupName(d.group_id) ?? 'outro grupo' : 'sem grupo';
      return { title: `Mudança de grupo para ${g}`, lines: d.reason ? [`Motivo: ${String(d.reason)}`] : [] };
    }
    case 'anonymise': return { title: 'Ficha anonimizada', lines: [] };
    case 'medical_read': return { title: 'Notas médicas consultadas', lines: [] };
  }
  const oldRow = (d.old ?? null) as Record<string, unknown> | null;
  const newRow = (d.new ?? null) as Record<string, unknown> | null;
  if (e.table_name === 'athlete_medical') {
    const verb = e.action === 'insert' ? 'adicionadas' : e.action === 'delete' ? 'apagadas' : 'alteradas';
    return { title: `Notas médicas ${verb}`, lines: [] };
  }
  if (e.table_name === 'athletes') {
    if (e.action === 'insert') return { title: 'Ficha criada', lines: [] };
    if (e.action === 'delete') return { title: 'Ficha apagada', lines: [] };
    const lines = diffLines(oldRow, newRow, ctx);
    return lines.length ? { title: 'Dados alterados', lines } : null;
  }
  if (e.table_name === 'athlete_private') {
    if (e.action === 'delete') return { title: 'Dados privados apagados', lines: [] };
    const lines = diffLines(oldRow, newRow, ctx);
    return lines.length ? { title: 'Dados privados alterados', lines } : null;
  }
  // Other tables only match by accident (attendance has no id, so its row_id is the athlete's); they have their own tabs.
  if (e.table_name) return null;
  return { title: e.action, lines: [] };
}
