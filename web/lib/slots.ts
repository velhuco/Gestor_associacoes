// Training timetable helpers: times are Lisbon wall-clock "HH:MM" (Postgres may add ":SS").
import type { Segment } from './format';

const TZ = 'Europe/Lisbon';
const TIME = /^([01]\d|2[0-3]):([0-5]\d)(?::[0-5]\d)?$/;
const DATE = /^\d{4}-\d{2}-\d{2}$/;

export const SEGMENT_KEYS: Segment[] = ['natacao', 'ciclismo', 'corrida', 'transicoes', 'outro'];
export const WEEKDAYS = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'];
export const WEEKDAYS_SHORT = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
export const END_BEFORE_START = 'A hora de fim tem de ser depois do início';

function minutes(t: string): number | null {
  const m = TIME.exec(t);
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
}

/** Minutes from start to end on the same day; null when end ≤ start (zero length or crossing midnight) or malformed. */
export function slotDuration(start: string, end: string): number | null {
  const a = minutes(start);
  const b = minutes(end);
  if (a === null || b === null || b <= a) return null;
  return b - a;
}

/** "HH:MM" of a start time plus a duration (used to show a slot's end). */
export function addMinutes(start: string, mins: number): string {
  const total = ((minutes(start) ?? 0) + mins) % 1440;
  return `${String(Math.floor(total / 60)).padStart(2, '0')}:${String(total % 60).padStart(2, '0')}`;
}

/** ISO weekday (Monday = 1 … Sunday = 7) of a calendar day YYYY-MM-DD. */
export function isoWeekday(day: string): number {
  const d = new Date(`${day}T00:00:00Z`).getUTCDay();
  return d === 0 ? 7 : d;
}

/** Calendar day YYYY-MM-DD shifted by whole days. */
export function addDays(day: string, n: number): string {
  return new Date(Date.parse(`${day}T00:00:00Z`) + n * 86_400_000).toISOString().slice(0, 10);
}

function lisbonParts(d: Date): Record<string, string> {
  const fmt = new Intl.DateTimeFormat('en-GB', {
    timeZone: TZ, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
  });
  return Object.fromEntries(fmt.formatToParts(d).map((p) => [p.type, p.value]));
}

/** "Sáb 12/12": the Lisbon day of a timestamp, as in the upcoming sessions list. */
export function weekdayShort(ts: string): string {
  const p = lisbonParts(new Date(ts));
  return `${WEEKDAYS_SHORT[isoWeekday(`${p.year}-${p.month}-${p.day}`) - 1]} ${p.day}/${p.month}`;
}

/** ISO UTC timestamp of a Lisbon wall-clock date and time (handles summer time). */
export function lisbonToUtc(day: string, time: string): string {
  const [y, mo, d] = day.split('-').map(Number);
  const mins = minutes(time) ?? 0;
  const wall = Date.UTC(y, mo - 1, d, Math.floor(mins / 60), mins % 60);
  let guess = wall;
  for (let i = 0; i < 2; i++) {
    const p = lisbonParts(new Date(guess));
    const seen = Date.UTC(Number(p.year), Number(p.month) - 1, Number(p.day), Number(p.hour), Number(p.minute));
    guess += wall - seen;
  }
  return new Date(guess).toISOString();
}

export type SlotRow = {
  group_id: string;
  weekday: number;
  start_time: string;
  duration_minutes: number;
  segment: Segment;
  location: string | null;
  valid_from: string | null;
  valid_to: string | null;
};

export type SlotInput = {
  id?: string;
  group_id: string;
  weekday: string | number;
  start: string;
  end: string;
  segment: string;
  location?: string;
  valid_from?: string;
  valid_to?: string;
};

export type Parsed<T> = { ok: true; value: T } | { ok: false; error: string };

/** Validates the slot form and turns it into a training_slots row. */
export function parseSlotInput(i: SlotInput): Parsed<SlotRow> {
  if (!i.group_id) return { ok: false, error: 'Escolha o grupo.' };
  const weekday = Number(i.weekday);
  if (!Number.isInteger(weekday) || weekday < 1 || weekday > 7) return { ok: false, error: 'Escolha o dia da semana.' };
  if (minutes(i.start) === null || minutes(i.end) === null) return { ok: false, error: 'Indique as horas no formato HH:MM.' };
  const duration = slotDuration(i.start, i.end);
  if (duration === null) return { ok: false, error: END_BEFORE_START };
  if (!SEGMENT_KEYS.includes(i.segment as Segment)) return { ok: false, error: 'Escolha o segmento.' };
  const from = i.valid_from?.trim() || null;
  const to = i.valid_to?.trim() || null;
  if ((from && !DATE.test(from)) || (to && !DATE.test(to))) return { ok: false, error: 'Data inválida.' };
  if (from && to && to < from) return { ok: false, error: 'A data “válido até” tem de ser depois de “válido desde”.' };
  return {
    ok: true,
    value: {
      group_id: i.group_id, weekday, start_time: i.start.slice(0, 5), duration_minutes: duration,
      segment: i.segment as Segment, location: i.location?.trim() || null, valid_from: from, valid_to: to,
    },
  };
}
