// TD-12: tell the admin when someone exports a lot, or at odd hours (zero trust: exports hold children's data).
// Pure, so it can be unit tested; the dashboard feeds it the last 24 hours of manual exports from audit_log.

export const EXPORTS_PER_DAY_LIMIT = 3;
const QUIET_START = 23; // 23:00 Lisbon
const QUIET_END = 7; //    07:00 Lisbon

export type ExportEvent = { at: string; actor: string | null };
export type ExportAlert = { actor: string; count: number; offHours: number; reasons: ('many' | 'off_hours')[] };

function lisbonHour(at: string): number {
  const h = new Intl.DateTimeFormat('en-GB', { timeZone: 'Europe/Lisbon', hour: '2-digit', hourCycle: 'h23' }).format(new Date(at));
  return Number(h);
}

export function isOffHours(at: string): boolean {
  const h = lisbonHour(at);
  return h >= QUIET_START || h < QUIET_END;
}

/** One alert per person who exported more than the limit in the window, or at least once outside 07:00–23:00 Lisbon. */
export function exportAlerts(events: ExportEvent[], limit = EXPORTS_PER_DAY_LIMIT): ExportAlert[] {
  const byActor = new Map<string, { count: number; offHours: number }>();
  for (const e of events) {
    if (!e.actor) continue; // the weekly dump runs as the system
    const s = byActor.get(e.actor) ?? { count: 0, offHours: 0 };
    s.count += 1;
    if (isOffHours(e.at)) s.offHours += 1;
    byActor.set(e.actor, s);
  }
  const out: ExportAlert[] = [];
  for (const [actor, s] of byActor) {
    const reasons: ExportAlert['reasons'] = [];
    if (s.count > limit) reasons.push('many');
    if (s.offHours > 0) reasons.push('off_hours');
    if (reasons.length) out.push({ actor, ...s, reasons });
  }
  return out.sort((a, b) => b.count - a.count);
}
