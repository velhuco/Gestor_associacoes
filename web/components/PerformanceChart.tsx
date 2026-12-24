import { ptDate } from '@/lib/format';
import { chartLayout, fmtPoint, type TestHistory } from '@/lib/performance';

const W = 600, H = 150, LEFT = 64, BOTTOM = 18, TOP = 18;

/**
 * One test of "Gráficos de performance": every result over time (oldest left), the latest labelled, the best
 * ringed, the value range on the left and the first and last dates below. Plain SVG, so it prints as vectors.
 */
export function PerformanceChart({ h }: { h: TestHistory }) {
  const plotW = W - LEFT - 8, plotH = H - TOP - BOTTOM;
  const pts = chartLayout(h.points, plotW, plotH).map(([x, y]) => [x + LEFT, y + TOP] as const);
  const values = h.points.map((p) => p.value);
  const lo = Math.min(...values), hi = Math.max(...values);
  const fmt = (v: number) => fmtPoint(h, { date: '', value: v });
  const last = pts[pts.length - 1];
  const bestIdx = h.points.indexOf(h.best);
  const label = `Gráfico de ${h.test.name}: ${h.points.length} resultados de ${ptDate(h.points[0].date)} a ${ptDate(h.latest.date)}, último ${fmtPoint(h, h.latest)}, melhor ${fmtPoint(h, h.best)}`;
  return (
    <svg viewBox={`0 0 ${W} ${H}`} width="100%" role="img" aria-label={label} data-testid={`chart-${h.test.id}`}
      style={{ display: 'block', maxWidth: W, fontFamily: 'inherit' }}>
      <line x1={LEFT} y1={TOP} x2={W - 8} y2={TOP} stroke="#e1e5dc" />
      <line x1={LEFT} y1={TOP + plotH} x2={W - 8} y2={TOP + plotH} stroke="#e1e5dc" />
      <text x={LEFT - 6} y={TOP + 4} textAnchor="end" fontSize="11" fill="#6b7466">{fmt(hi)}</text>
      {hi !== lo && <text x={LEFT - 6} y={TOP + plotH} textAnchor="end" fontSize="11" fill="#6b7466">{fmt(lo)}</text>}
      {pts.length > 1 && (
        <polyline points={pts.map(([x, y]) => `${x},${y}`).join(' ')} fill="none" stroke="#5e8c1f" strokeWidth="2.2" strokeLinejoin="round" />
      )}
      {pts.map(([x, y], i) => <circle key={i} cx={x} cy={y} r={i === pts.length - 1 ? 5 : 3.5} fill="#5e8c1f" />)}
      {bestIdx >= 0 && <circle cx={pts[bestIdx][0]} cy={pts[bestIdx][1]} r="8" fill="none" stroke="#2f4a12" strokeWidth="1.5" />}
      <text x={Math.min(Math.max(last[0], LEFT + 30), W - 30)} y={Math.max(last[1] - 10, 12)} textAnchor="middle" fontSize="12" fontWeight="700" fill="#1c2417">
        {fmtPoint(h, h.latest)}
      </text>
      <text x={LEFT} y={H - 3} fontSize="11" fill="#6b7466">{ptDate(h.points[0].date)}</text>
      <text x={(LEFT + W - 8) / 2} y={H - 3} textAnchor="middle" fontSize="11" fill="#6b7466">{h.points.length} resultados</text>
      <text x={W - 8} y={H - 3} textAnchor="end" fontSize="11" fill="#6b7466">{ptDate(h.latest.date)}</text>
    </svg>
  );
}
