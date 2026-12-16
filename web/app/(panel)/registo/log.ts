// Change log helpers: action labels, a one-line summary of each entry, and Lisbon day boundaries for the filter.

export const ACTIONS: Record<string, string> = {
  insert: 'Criação',
  update: 'Alteração',
  delete: 'Eliminação',
  import: 'Importação',
  export: 'Exportação',
  medical_read: 'Leitura de notas médicas',
  move: 'Mudança de grupo',
  season_change: 'Mudança de época',
  settings: 'Definições do clube',
  age_rules: 'Regras de idade',
  anonymise: 'Anonimização',
  user_created: 'Conta criada',
  user_disabled: 'Conta desativada',
  user_enabled: 'Conta reativada',
  password_reset: 'Palavra-passe reposta',
};

export function actionLabel(a: string): string {
  return ACTIONS[a] ?? a;
}

type Json = Record<string, unknown>;
const IGNORED = new Set(['updated_at', 'created_at']);
const show = (v: unknown) => (v === null || v === undefined ? '—' : typeof v === 'object' ? JSON.stringify(v) : String(v));

/** Name of the record a row change touched, when the row has one. */
export function recordLabel(details: unknown): string {
  const d = (details ?? {}) as { old?: Json | null; new?: Json | null };
  const r = d.new ?? d.old;
  if (!r) return '';
  if (typeof r.first_name === 'string') return `${r.first_name} ${r.last_name ?? ''}`.trim();
  if (typeof r.name === 'string') return r.name;
  return '';
}

/** "status: active → injured; group_id: … → …" for updates; compact JSON for business events. */
export function summarize(action: string, details: unknown, max = 200): string {
  const d = (details ?? {}) as Json;
  let out: string;
  if (action === 'update' && d.old && d.new) {
    const o = d.old as Json, n = d.new as Json;
    const keys = Object.keys(n).filter((k) => !IGNORED.has(k) && JSON.stringify(o[k]) !== JSON.stringify(n[k]));
    out = keys.length ? keys.map((k) => `${k}: ${show(o[k])} → ${show(n[k])}`).join('; ') : 'sem diferenças';
  } else if ((action === 'insert' || action === 'delete') && ('new' in d || 'old' in d)) {
    out = '';
  } else {
    out = Object.keys(d).length ? JSON.stringify(d) : '';
  }
  return out.length > max ? out.slice(0, max - 1) + '…' : out;
}

function lisbonOffsetMs(t: number): number {
  const p = Object.fromEntries(new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Europe/Lisbon', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23',
  }).formatToParts(new Date(t)).map((x) => [x.type, x.value]));
  return Date.UTC(+p.year, +p.month - 1, +p.day, +p.hour, +p.minute, +p.second) - Math.floor(t / 1000) * 1000;
}

/** UTC instant of 00:00 in Lisbon on `day` (YYYY-MM-DD). */
export function lisbonStartOfDay(day: string): Date {
  const [y, m, d] = day.split('-').map(Number);
  const naive = Date.UTC(y, m - 1, d);
  const guess = naive - lisbonOffsetMs(naive);
  return new Date(naive - lisbonOffsetMs(guess));
}

/** UTC instant of 00:00 in Lisbon on the day after `day` (exclusive upper bound). */
export function lisbonEndOfDay(day: string): Date {
  const [y, m, d] = day.split('-').map(Number);
  const next = new Date(Date.UTC(y, m - 1, d + 1)).toISOString().slice(0, 10);
  return lisbonStartOfDay(next);
}

export const DAY = /^\d{4}-\d{2}-\d{2}$/;
