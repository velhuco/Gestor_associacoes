import { describe, expect, it } from 'vitest';
import { exportAlerts, isOffHours } from '@/lib/export-alerts';

describe('isOffHours (Lisbon)', () => {
  it('uses Lisbon time, winter and summer', () => {
    expect(isOffHours('2026-12-16T22:59:00Z')).toBe(false); // 22:59 WET
    expect(isOffHours('2026-12-16T23:00:00Z')).toBe(true); //  23:00 WET
    expect(isOffHours('2026-12-17T06:59:00Z')).toBe(true); //  06:59 WET
    expect(isOffHours('2026-12-17T07:00:00Z')).toBe(false);
    expect(isOffHours('2026-07-01T22:30:00Z')).toBe(true); //  23:30 WEST
    expect(isOffHours('2026-07-01T06:30:00Z')).toBe(false); // 07:30 WEST
  });
});

describe('exportAlerts', () => {
  const day = (h: number, actor: string | null = 'a') => ({ at: `2026-12-16T${String(h).padStart(2, '0')}:00:00Z`, actor });

  it('is quiet for normal use', () => {
    expect(exportAlerts([day(9), day(12), day(18), day(10, 'b')])).toEqual([]);
  });

  it('flags more than the limit per person', () => {
    expect(exportAlerts([day(9), day(10), day(11), day(12)])).toEqual([
      { actor: 'a', count: 4, offHours: 0, reasons: ['many'] },
    ]);
  });

  it('flags an export at night', () => {
    expect(exportAlerts([day(2, 'b')])).toEqual([{ actor: 'b', count: 1, offHours: 1, reasons: ['off_hours'] }]);
  });

  it('ignores the weekly dump (no actor)', () => {
    expect(exportAlerts([day(1, null), day(2, null), day(3, null), day(4, null)])).toEqual([]);
  });
});
