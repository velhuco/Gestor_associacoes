import { describe, expect, it } from 'vitest';
import { ptDate } from '@/lib/format';
import {
  chartLayout, fmtPoint, isMinor, periodLabel, periodStart, reportFilename, reportTests, testHistories, type TestDef,
} from '@/lib/performance';

const swim: TestDef = { id: 't-swim', name: '50 m livres', segment: 'natacao', unit: 'time', better: 'lower' };
const run: TestDef = { id: 't-run', name: '1000 m', segment: 'corrida', unit: 'time', better: 'lower' };
const jump: TestDef = { id: 't-jump', name: 'Salto horizontal', segment: 'outro', unit: 'distance', better: 'higher' };
const results = [
  { test_id: 't-swim', date: '2026-11-02', value: 40.8 },
  { test_id: 't-swim', date: '2026-05-02', value: '41.9' }, // numeric comes back as text from PostgREST
  { test_id: 't-swim', date: '2025-12-20', value: 39.5 },
  { test_id: 't-run', date: '2026-10-10', value: 242 },
  { test_id: 't-jump', date: '2025-03-01', value: 1.8 },
  { test_id: 't-jump', date: '2025-02-01', value: 1.9 },
  { test_id: 't-unknown', date: '2026-01-01', value: 1 },
];
const today = '2026-12-11';

describe('testHistories', () => {
  it('groups by test, oldest first, with latest and best in the right direction', () => {
    const hs = testHistories(results, [swim, run, jump]);
    expect(hs.map((h) => h.test.name)).toEqual(['1000 m', '50 m livres', 'Salto horizontal']);
    const s = hs[1];
    expect(s.points.map((p) => p.date)).toEqual(['2025-12-20', '2026-05-02', '2026-11-02']);
    expect(s.latest).toEqual({ date: '2026-11-02', value: 40.8 });
    expect(s.best).toEqual({ date: '2025-12-20', value: 39.5 });
    expect(hs[2].best.value).toBe(1.9); // higher is better
    expect(fmtPoint(s, s.latest)).toBe('0:40.8');
  });
});

describe('report tests', () => {
  it('"Simples" keeps the period (season = calendar year); "Performance" keeps every result', () => {
    const simple = reportTests('simples', 'epoca', today, results, [swim, run, jump]);
    expect(simple.map((h) => h.test.name)).toEqual(['1000 m', '50 m livres']);
    expect(simple[1].latest.date).toBe('2026-11-02');
    expect(simple[1].points).toHaveLength(2);
    const last12 = reportTests('simples', '12meses', today, results, [swim, run, jump]);
    expect(last12[1].points).toHaveLength(3);
    const perf = reportTests('performance', 'epoca', today, results, [swim, run, jump]);
    expect(perf.map((h) => h.points.length)).toEqual([1, 3, 2]);
  });

  it('periods and labels', () => {
    expect(periodStart('epoca', today)).toBe('2026-01-01');
    expect(periodStart('12meses', today)).toBe('2025-12-12');
    expect(periodStart('12meses', '2027-01-01')).toBe('2026-01-02');
    expect(periodLabel('simples', 'epoca', today, ptDate)).toBe('Época 2026');
    expect(periodLabel('simples', '12meses', today, ptDate)).toBe('Últimos 12 meses (12/12/2025 a 11/12/2026)');
    expect(periodLabel('performance', '12meses', today, ptDate)).toBe('Histórico completo');
  });

  it('file name, ASCII only', () => {
    expect(reportFilename('simples', 'João Maria', 'da Conceição Gonçalves', today)).toBe('relatorio-joao-goncalves-11-12-2026');
    expect(reportFilename('performance', 'Zoë', "O'Neill", today)).toBe('performance-zoe-oneill-11-12-2026');
    expect(reportFilename('simples', '', '', today)).toBe('relatorio-atleta-11-12-2026');
  });

  it('minor until the 18th birthday; unknown birth date counts as a minor', () => {
    expect(isMinor('2008-12-12', today)).toBe(true);
    expect(isMinor('2008-12-11', today)).toBe(false);
    expect(isMinor(null, today)).toBe(true);
  });
});

describe('chartLayout', () => {
  it('spaces points by date and puts bigger values higher (SVG y down)', () => {
    const pts = chartLayout([
      { date: '2026-01-01', value: 10 }, { date: '2026-01-02', value: 20 }, { date: '2026-01-05', value: 15 },
    ], 116, 56);
    expect(pts).toEqual([[8, 48], [33, 8], [108, 28]]);
    expect(chartLayout([{ date: '2026-01-01', value: 3 }], 100, 50)).toEqual([[50, 25]]);
    expect(chartLayout([], 100, 50)).toEqual([]);
  });
});
