// Number and time formatting for the athlete record tabs (pt-PT: decimal comma for measurements).

/** Seconds as m:ss or h:mm:ss; tenths kept when present ("41.2" → "0:41.2"). null → "—". */
export function fmtSeconds(s: number | string | null | undefined): string {
  if (s === null || s === undefined || s === '') return '—';
  const n = Number(s);
  if (!Number.isFinite(n)) return '—';
  const tenths = Math.round(n * 10) % 10;
  const whole = Math.floor(Math.round(n * 10) / 10);
  const h = Math.floor(whole / 3600), m = Math.floor((whole % 3600) / 60), sec = whole % 60;
  const ss = String(sec).padStart(2, '0') + (tenths ? `.${tenths}` : '');
  return h > 0 ? `${h}:${String(m).padStart(2, '0')}:${ss}` : `${m}:${ss}`;
}

/** Decimal with a comma and a fixed number of digits; null → "—". */
export function fmtDecimal(v: number | string | null | undefined, digits = 1): string {
  if (v === null || v === undefined || v === '') return '—';
  const n = Number(v);
  if (!Number.isFinite(n)) return '—';
  return n.toFixed(digits).replace('.', ',');
}

export type TestUnit = 'time' | 'distance' | 'reps' | 'points' | 'cm' | 'percent';

export function fmtTestValue(v: number | string | null | undefined, unit: TestUnit): string {
  if (v === null || v === undefined) return '—';
  const n = Number(v);
  switch (unit) {
    case 'time': return fmtSeconds(n);
    case 'distance': return `${String(n).replace('.', ',')} m`;
    case 'points': return `${String(n).replace('.', ',')} pts`;
    case 'cm': return `${String(n).replace('.', ',')} cm`;
    case 'percent': return `${String(n).replace('.', ',')} %`;
    default: return String(n).replace('.', ',');
  }
}

/** "7.º / 3.º esc." from the overall and category positions. */
export function fmtPositions(overall: number | null, category: number | null): string {
  const parts = [overall ? `${overall}.º` : null, category ? `${category}.º esc.` : null].filter(Boolean);
  return parts.length ? parts.join(' / ') : '—';
}

/** anonymise_athlete() leaves first_name 'Anonimizado' and last_name = the first 8 characters of the id. */
export function isAnonymised(a: { id: string; first_name: string; last_name: string }): boolean {
  return a.first_name === 'Anonimizado' && a.last_name === a.id.slice(0, 8);
}

/** Name shown in lists and headers: "Anónimo" for an anonymised record. */
export function athleteName(a: { id: string; first_name: string; last_name: string }): string {
  return isAnonymised(a) ? 'Anónimo' : `${a.first_name} ${a.last_name}`;
}
