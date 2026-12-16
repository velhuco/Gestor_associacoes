// A new body measurement, checked the same way as in the phone app (app/lib/data/measurements_repository.dart)
// and within the database limits.

export const RANGES = {
  weight: [10, 200],
  height: [80, 230],
  sitting: [40, 130],
  leg: [30, 130],
} as const;

export type MeasurementInput = {
  date: string; // yyyy-mm-dd
  weightKg: number | null;
  heightCm: number | null;
  sittingHeightCm: number | null;
  legLengthCm: number | null;
  alavancaManual: number | null;
};

/** "42,5" or "42.5" → 42.5; blank → null; anything else → NaN (refused by validateMeasurement). */
export function parsePtNumber(s: string | null | undefined): number | null {
  const t = String(s ?? '').trim().replace(',', '.');
  if (!t) return null;
  return /^-?\d+(\.\d+)?$/.test(t) ? Number(t) : NaN;
}

/** Today's date in Lisbon as yyyy-mm-dd. */
export function lisbonToday(now: Date = new Date()): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Lisbon', year: 'numeric', month: '2-digit', day: '2-digit' }).format(now);
}

/** Field errors; empty when it can be saved. Keys: date, weight, height, sitting, leg, alavanca, form. */
export function validateMeasurement(m: MeasurementInput, today: string): Record<string, string> {
  const e: Record<string, string> = {};
  const out = (v: number, [lo, hi]: readonly [number, number]) => !(v >= lo && v <= hi); // NaN is out too
  if (!/^\d{4}-\d{2}-\d{2}$/.test(m.date)) e.date = 'Indique a data';
  else if (m.date > today) e.date = 'A data não pode ser futura';
  if (m.weightKg !== null && out(m.weightKg, RANGES.weight)) e.weight = 'Peso fora do intervalo';
  if (m.heightCm !== null && out(m.heightCm, RANGES.height)) e.height = 'Altura fora do intervalo';
  if (m.sittingHeightCm !== null && out(m.sittingHeightCm, RANGES.sitting)) e.sitting = 'Altura sentado fora do intervalo';
  else if (m.sittingHeightCm !== null && m.heightCm !== null && !e.height && m.sittingHeightCm >= m.heightCm) e.sitting = 'Tem de ser menor que a altura';
  if (m.legLengthCm !== null && out(m.legLengthCm, RANGES.leg)) e.leg = 'Perna fora do intervalo';
  else if (m.legLengthCm !== null && m.heightCm !== null && !e.height && m.legLengthCm >= m.heightCm) e.leg = 'Tem de ser menor que a altura';
  if (m.alavancaManual !== null && !(Number.isFinite(m.alavancaManual) && m.alavancaManual > 0)) e.alavanca = 'Valor inválido';
  if (m.weightKg === null && m.heightCm === null && m.sittingHeightCm === null && m.legLengthCm === null && m.alavancaManual === null) {
    e.form = 'Indique pelo menos um valor';
  }
  return e;
}
