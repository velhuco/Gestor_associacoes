// FTP escalão from the escaloes table: age reached in the season year (ref_year − birth year), as in escalao_for().
export type Escalao = { name: string; ages: string };

/** Postgres int4range text, e.g. "[7,9)" or "[20,)", as [lower, upper) bounds. */
export function parseIntRange(r: string): [number, number] {
  const m = /^([[(])(-?\d*),(-?\d*)([\])])$/.exec(r.trim());
  if (!m) return [NaN, NaN];
  const lo = m[2] === '' ? -Infinity : Number(m[2]) + (m[1] === '(' ? 1 : 0);
  const hi = m[3] === '' ? Infinity : Number(m[3]) + (m[4] === ']' ? 1 : 0);
  return [lo, hi];
}

export function escalaoFor(dob: string | null, refYear: number, escaloes: Escalao[]): string | null {
  if (!dob) return null;
  const age = refYear - Number(dob.slice(0, 4));
  const hit = escaloes.find((e) => {
    const [lo, hi] = parseIntRange(e.ages);
    return age >= lo && age < hi;
  });
  return hit?.name ?? null;
}
