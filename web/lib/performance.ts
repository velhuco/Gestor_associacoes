// "Gráficos de performance" and the athlete PDF report (Simples / Performance), as in the app.
import { fmtTestValue, type TestUnit } from './athlete-format';
import type { Segment } from './format';

export type TestDef = { id: string; name: string; segment: Segment; unit: TestUnit; better: 'lower' | 'higher' };
export type ResultRow = { test_id: string; date: string; value: number | string };
export type Point = { date: string; value: number };

/** One athlete's results on one test: every point oldest first, with the latest and the best. */
export type TestHistory = { test: TestDef; points: Point[]; latest: Point; best: Point };

const isBetter = (a: number, b: number, better: TestDef['better']) => (better === 'lower' ? a < b : a > b);

/** Results grouped by test (only those whose test is known), sorted by test name; [keep] filters the days. */
export function testHistories(results: ResultRow[], tests: TestDef[], keep: (day: string) => boolean = () => true): TestHistory[] {
  const byId = new Map(tests.map((t) => [t.id, t]));
  const groups = new Map<string, Point[]>();
  for (const r of results) {
    if (!byId.has(r.test_id) || !keep(r.date)) continue;
    const list = groups.get(r.test_id) ?? [];
    list.push({ date: r.date, value: Number(r.value) });
    groups.set(r.test_id, list);
  }
  const out: TestHistory[] = [];
  for (const [id, pts] of groups) {
    const test = byId.get(id)!;
    pts.sort((a, b) => a.date.localeCompare(b.date));
    let best = pts[0];
    for (const p of pts) if (isBetter(p.value, best.value, test.better)) best = p;
    out.push({ test, points: pts, latest: pts[pts.length - 1], best });
  }
  return out.sort((a, b) => a.test.name.localeCompare(b.test.name, 'pt'));
}

/**
 * Where each point goes in an SVG box of [width] × [height] (y grows downwards): dates spaced by time, the
 * lowest value at the bottom and the highest at the top, [pad] around. One point, or equal values, sit in the middle.
 */
export function chartLayout(points: Point[], width: number, height: number, pad = 8): [number, number][] {
  if (!points.length) return [];
  const w = width - 2 * pad, h = height - 2 * pad;
  const t = points.map((p) => Date.parse(`${p.date}T00:00:00Z`));
  const t0 = t[0], t1 = t[t.length - 1];
  let lo = Math.min(...points.map((p) => p.value)), hi = Math.max(...points.map((p) => p.value));
  if (hi - lo < 1e-9) { lo -= 1; hi += 1; }
  return points.map((p, i) => [
    t1 === t0 ? width / 2 : pad + ((t[i] - t0) / (t1 - t0)) * w,
    height - pad - ((p.value - lo) / (hi - lo)) * h,
  ]);
}

export const fmtPoint = (h: TestHistory, p: Point) => fmtTestValue(p.value, h.test.unit);

// ---- report -------------------------------------------------------------------------------------------------

export type ReportKind = 'simples' | 'performance';
export type ReportPeriod = 'epoca' | '12meses';

/** First day of the period ending on [today] (YYYY-MM-DD). Época = the calendar year, as in the app. */
export function periodStart(period: ReportPeriod, today: string): string {
  const [y, m, d] = today.split('-').map(Number);
  if (period === 'epoca') return `${y}-01-01`;
  const next = new Date(Date.UTC(y - 1, m - 1, d + 1));
  return next.toISOString().slice(0, 10);
}

export function periodLabel(kind: ReportKind, period: ReportPeriod, today: string, fmt: (d: string) => string): string {
  if (kind === 'performance') return 'Histórico completo';
  return period === 'epoca' ? `Época ${today.slice(0, 4)}` : `Últimos 12 meses (${fmt(periodStart(period, today))} a ${fmt(today)})`;
}

/** The tests a report shows: the period's results for "Simples", every result for "Performance". */
export function reportTests(kind: ReportKind, period: ReportPeriod, today: string, results: ResultRow[], tests: TestDef[]): TestHistory[] {
  const from = periodStart(period, today);
  return testHistories(results, tests, kind === 'performance' ? (d) => d <= today : (d) => d >= from && d <= today);
}

/** "relatorio-joao-goncalves-11-12-2026" / "performance-…": the name the browser suggests for the saved PDF. */
export function reportFilename(kind: ReportKind, firstName: string, lastName: string, today: string): string {
  const slug = (s: string) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]/g, '');
  const first = slug(firstName.trim().split(/\s+/)[0] ?? ''), last = slug(lastName.trim().split(/\s+/).pop() ?? '');
  const who = [first, last].filter(Boolean).join('-') || 'atleta';
  const [y, m, d] = today.split('-');
  return `${kind === 'performance' ? 'performance' : 'relatorio'}-${who}-${d}-${m}-${y}`;
}

/** Under 18 on [today]; an unknown birth date counts as a minor (the warning is shown). */
export function isMinor(dob: string | null, today: string): boolean {
  if (!dob) return true;
  const age = Number(today.slice(0, 4)) - Number(dob.slice(0, 4)) - (today.slice(5) < dob.slice(5) ? 1 : 0);
  return age < 18;
}

export const MINOR_WARNING = 'Contém dados pessoais de um menor. Partilhe apenas com o atleta / encarregado.';
