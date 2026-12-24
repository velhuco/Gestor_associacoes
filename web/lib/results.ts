// Race results, test results and coach assessments typed in the panel. Values are read exactly like SQL
// public.parse_test_value (supabase/migrations/20261210000600_performance.sql) and the phone app
// (app/lib/util/test_value.dart), so a value means the same wherever it was typed.
import type { TestUnit } from './athlete-format';

const NUMBER = /^-?\d+(\.\d+)?$/;
const TIME = /^\d+(:\d{1,2}){0,2}(\.\d+)?$/;
const FUTURE = 'A data não pode ser no futuro.';

/** Seconds for a time ("1:05,3", "65.3", "1:02:03"), otherwise a number; null for anything SQL would refuse. */
export function parseTestValue(input: string, unit: TestUnit): number | null {
  const s = input.replace(/,/g, '.').replace(/^ +| +$/g, '');
  if (unit !== 'time') return NUMBER.test(s) ? Number(s) : null;
  if (!TIME.test(s)) return null;
  const dot = s.indexOf('.');
  const whole = dot < 0 ? s : s.slice(0, dot);
  const fraction = dot < 0 ? '' : s.slice(dot);
  const parts = whole.split(':').map(Number);
  const n = parts.length;
  if (n >= 2 && parts[n - 1] >= 60) return null;
  if (n === 3 && parts[1] >= 60) return null;
  const seconds = n === 1 ? parts[0] : n === 2 ? parts[0] * 60 + parts[1] : parts[0] * 3600 + parts[1] * 60 + parts[2];
  return Number(`${seconds}${fraction}`); // from the decimal text, so 1:05,3 is exactly 65.3
}

const pad2 = (n: number) => String(n).padStart(2, '0');

/** Seconds back to what a coach types ("1:05,25", "1:02:03"); every decimal is kept. null → "". */
export function secondsToInput(v: number | string | null | undefined): string {
  if (v === null || v === undefined || v === '') return '';
  const [int, frac] = String(Number(v)).split('.');
  const whole = Number(int);
  const h = Math.floor(whole / 3600), m = Math.floor((whole % 3600) / 60), s = whole % 60;
  const clock = h > 0 ? `${h}:${pad2(m)}:${pad2(s)}` : `${m}:${pad2(s)}`;
  return frac ? `${clock},${frac}` : clock;
}

export function valueToInput(v: number | string, unit: TestUnit): string {
  return unit === 'time' ? secondsToInput(v) : String(Number(v)).replace('.', ',');
}

export const formatHint = (unit: TestUnit) => (unit === 'time' ? 'Formato: m:ss,d' : 'Formato: número (ex.: 12,5)');

function dateError(date: string, today: string): string | null {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return 'Indique a data.';
  return date > today ? FUTURE : null;
}

// ---- races ----

export type RaceInput = {
  date: string; eventName: string; distance: string; category: string;
  overall: string; swim: string; t1: string; bike: string; t2: string; run: string;
  positionOverall: string; positionCategory: string;
};
export type RaceRow = {
  date: string; event_name: string; distance: string | null; category: string | null;
  overall_seconds: number | null; swim_seconds: number | null; t1_seconds: number | null; bike_seconds: number | null;
  t2_seconds: number | null; run_seconds: number | null; position_overall: number | null; position_category: number | null;
};
export const RACE_TIMES = [
  ['overall', 'overall_seconds', 'Tempo final'], ['swim', 'swim_seconds', 'Natação'], ['t1', 't1_seconds', 'T1'],
  ['bike', 'bike_seconds', 'Ciclismo'], ['t2', 't2_seconds', 'T2'], ['run', 'run_seconds', 'Corrida'],
] as const;

export function validateRace(r: RaceInput, today: string): { errors: Record<string, string>; row: RaceRow } {
  const errors: Record<string, string> = {};
  const d = dateError(r.date, today);
  if (d) errors.date = d;
  if (!r.eventName.trim()) errors.eventName = 'Indique o nome da prova.';
  const times: Record<string, number | null> = {};
  for (const [key, col] of RACE_TIMES) {
    const t = r[key].trim();
    const v = t ? parseTestValue(t, 'time') : null;
    if (t && v === null) errors[key] = 'Formato: m:ss,d ou h:mm:ss';
    times[col] = v;
  }
  const pos = (key: 'positionOverall' | 'positionCategory') => {
    const t = r[key].trim();
    if (!t) return null;
    if (!/^\d+$/.test(t) || Number(t) < 1) { errors[key] = 'Um número inteiro a partir de 1.'; return null; }
    return Number(t);
  };
  const text = (s: string) => s.trim() || null;
  const row = {
    date: r.date, event_name: r.eventName.trim(), distance: text(r.distance), category: text(r.category),
    ...times, position_overall: pos('positionOverall'), position_category: pos('positionCategory'),
  } as RaceRow;
  return { errors, row };
}

// ---- tests ----

export function validateTestResult(r: { testId: string; date: string; value: string }, unit: TestUnit, today: string):
  { errors: Record<string, string>; value: number | null } {
  const errors: Record<string, string> = {};
  if (!r.testId) errors.testId = 'Escolha o teste.';
  const d = dateError(r.date, today);
  if (d) errors.date = d;
  const value = parseTestValue(r.value, unit);
  if (value === null) errors.value = formatHint(unit);
  return { errors, value };
}

// ---- assessments ----

export const ASSESSMENT_SEGMENTS = ['natacao', 'ciclismo', 'corrida', 'transicoes'] as const;

export function validateAssessment(a: { date: string; segment: string; score: number }, today: string): { errors: Record<string, string> } {
  const errors: Record<string, string> = {};
  const d = dateError(a.date, today);
  if (d) errors.date = d;
  if (!(ASSESSMENT_SEGMENTS as readonly string[]).includes(a.segment)) errors.segment = 'Escolha o segmento.';
  if (!Number.isInteger(a.score) || a.score < 1 || a.score > 5) errors.score = 'De 1 a 5.';
  return { errors };
}
