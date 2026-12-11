// group_age_rules.ages is an int4range; Postgres returns it canonical, e.g. "[6,9)" for ages 6–8.
export type Ages = { min: number; max: number };

export function parseAgeRange(range: string | null | undefined): Ages | null {
  const m = range?.match(/^\[(\d+),(\d+)([\])])$/);
  if (!m) return null;
  const min = Number(m[1]);
  const max = Number(m[2]) - (m[3] === ')' ? 1 : 0);
  return max >= min ? { min, max } : null;
}

export function formatAges(range: string | null | undefined): string {
  const a = parseAgeRange(range);
  if (!a) return '—';
  return a.min === a.max ? String(a.min) : `${a.min}–${a.max}`;
}

export function validateAges(minText: string, maxText: string): { range: string | null } | { error: string } {
  const lo = minText.trim();
  const hi = maxText.trim();
  if (!lo && !hi) return { range: null };
  if (!lo || !hi) return { error: 'Indique a idade mínima e a máxima, ou deixe as duas vazias.' };
  const ok = (s: string) => /^\d{1,2}$/.test(s);
  if (!ok(lo) || !ok(hi)) return { error: 'As idades têm de ser números inteiros entre 0 e 99.' };
  const min = Number(lo);
  const max = Number(hi);
  if (min > max) return { error: 'A idade mínima não pode ser maior do que a máxima.' };
  return { range: `[${min},${max + 1})` };
}
