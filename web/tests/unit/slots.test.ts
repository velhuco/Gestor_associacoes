import { describe, expect, it } from 'vitest';
import { addMinutes, isoWeekday, lisbonToUtc, parseSlotInput, slotDuration, weekdayShort } from '@/lib/slots';

describe('slotDuration', () => {
  it('counts the minutes between start and end', () => {
    expect(slotDuration('19:15', '20:15')).toBe(60);
    expect(slotDuration('19:20', '20:10')).toBe(50);
  });
  it('is null when end is not after start (zero length or crossing midnight)', () => {
    expect(slotDuration('20:10', '20:10')).toBeNull();
    expect(slotDuration('23:30', '00:30')).toBeNull();
  });
  it('is null for malformed times', () => {
    expect(slotDuration('', '20:00')).toBeNull();
    expect(slotDuration('19:00', '24:30')).toBeNull();
    expect(slotDuration('7pm', '20:00')).toBeNull();
  });
  it('accepts seconds as Postgres returns them', () => {
    expect(slotDuration('19:15:00', '20:15:00')).toBe(60);
  });
});

describe('addMinutes', () => {
  it('gives the end time of a slot', () => {
    expect(addMinutes('19:20:00', 50)).toBe('20:10');
    expect(addMinutes('08:10', 50)).toBe('09:00');
  });
});

describe('isoWeekday / weekdayShort', () => {
  it('uses ISO numbering (Monday = 1, Sunday = 7)', () => {
    expect(isoWeekday('2027-01-04')).toBe(1);
    expect(isoWeekday('2027-01-10')).toBe(7);
  });
  it('labels a session day in Lisbon', () => {
    expect(weekdayShort('2026-12-12T10:00:00Z')).toBe('Sáb 12/12');
    // 23:30 UTC on 31 May is already 1 June in Lisbon (UTC+1)
    expect(weekdayShort('2027-05-31T23:30:00Z')).toBe('Ter 01/06');
  });
});

describe('lisbonToUtc', () => {
  it('converts Lisbon wall time to UTC in winter and summer', () => {
    expect(lisbonToUtc('2027-01-05', '19:20')).toBe('2027-01-05T19:20:00.000Z');
    expect(lisbonToUtc('2027-07-06', '19:20')).toBe('2027-07-06T18:20:00.000Z');
  });
});

describe('parseSlotInput', () => {
  const base = { group_id: 'g', weekday: '2', start: '19:15', end: '20:15', segment: 'corrida', location: ' Pista ', valid_from: '', valid_to: '' };
  it('builds the row with the duration', () => {
    const r = parseSlotInput(base);
    expect(r.ok && r.value).toMatchObject({ weekday: 2, start_time: '19:15', duration_minutes: 60, segment: 'corrida', location: 'Pista', valid_from: null });
  });
  it('rejects end before start', () => {
    expect(parseSlotInput({ ...base, end: '19:15' })).toEqual({ ok: false, error: 'A hora de fim tem de ser depois do início' });
  });
  it('rejects a validity window that ends before it starts', () => {
    const r = parseSlotInput({ ...base, valid_from: '2027-02-01', valid_to: '2027-01-01' });
    expect(r.ok).toBe(false);
  });
});
