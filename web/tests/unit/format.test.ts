import { describe, expect, it } from 'vitest';
import { daysUntil, ptDate, ptDateTime, ptTime, segmentLabel } from '../../lib/format';

describe('ptDate', () => {
  it('formats a date-only string without shifting the day', () => {
    expect(ptDate('2026-12-11')).toBe('11/12/2026');
  });
  it('formats a timestamp in Lisbon time', () => {
    expect(ptDate('2026-12-31T23:30:00Z')).toBe('31/12/2026');
    expect(ptDate('2027-06-30T23:30:00Z')).toBe('01/07/2027');
  });
});

describe('ptTime / ptDateTime', () => {
  it('uses Lisbon summer time', () => {
    expect(ptDateTime('2027-07-06T18:20:00Z')).toBe('06/07/2027 19:20');
    expect(ptTime('2027-07-06T18:20:00Z')).toBe('19:20');
  });
  it('uses Lisbon winter time', () => {
    expect(ptDateTime('2026-12-08T18:40:00Z')).toBe('08/12/2026 18:40');
  });
});

describe('segmentLabel', () => {
  it('maps every segment to Portuguese', () => {
    expect(segmentLabel('natacao')).toBe('Natação');
    expect(segmentLabel('ciclismo')).toBe('Ciclismo');
    expect(segmentLabel('corrida')).toBe('Corrida');
    expect(segmentLabel('transicoes')).toBe('Transições');
    expect(segmentLabel('outro')).toBe('Outro');
  });
});

describe('daysUntil', () => {
  it('counts whole days between two date-only strings, across DST', () => {
    expect(daysUntil('2026-12-31', '2026-12-11')).toBe(20);
    expect(daysUntil('2027-04-01', '2027-03-20')).toBe(12);
    expect(daysUntil('2026-12-10', '2026-12-11')).toBe(-1);
  });
});
