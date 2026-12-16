// pt-PT display helpers. Timestamps are shown in Europe/Lisbon; date-only strings are calendar days and never shift.
const TZ = 'Europe/Lisbon';
const DATE_ONLY = /^(\d{4})-(\d{2})-(\d{2})$/;

export type Segment = 'natacao' | 'ciclismo' | 'corrida' | 'transicoes' | 'outro';

function parts(d: string | Date): Record<string, string> {
  const date = typeof d === 'string' ? new Date(d) : d;
  const fmt = new Intl.DateTimeFormat('pt-PT', {
    timeZone: TZ, day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
  });
  return Object.fromEntries(fmt.formatToParts(date).map((p) => [p.type, p.value]));
}

export function ptDate(d: string | Date): string {
  if (typeof d === 'string') {
    const m = DATE_ONLY.exec(d);
    if (m) return `${m[3]}/${m[2]}/${m[1]}`;
  }
  const p = parts(d);
  return `${p.day}/${p.month}/${p.year}`;
}

export function ptTime(d: string | Date): string {
  const p = parts(d);
  return `${p.hour}:${p.minute}`;
}

export function ptDateTime(d: string | Date): string {
  return `${ptDate(d)} ${ptTime(d)}`;
}

const SEGMENTS: Record<Segment, string> = {
  natacao: 'Natação', ciclismo: 'Ciclismo', corrida: 'Corrida', transicoes: 'Transições', outro: 'Outro',
};
export function segmentLabel(s: Segment): string {
  return SEGMENTS[s];
}

/** Today's calendar date in Lisbon, as YYYY-MM-DD. */
export function lisbonToday(now: Date = new Date()): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: TZ }).format(now);
}

/** Whole days from `today` to `day` (both YYYY-MM-DD); negative when `day` is in the past. */
export function daysUntil(day: string, today: string): number {
  return Math.round((Date.parse(`${day}T00:00:00Z`) - Date.parse(`${today}T00:00:00Z`)) / 86_400_000);
}
