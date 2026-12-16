import { describe, expect, it } from 'vitest';
import { actionLabel, lisbonEndOfDay, lisbonStartOfDay, recordLabel, summarize } from '../../app/(panel)/registo/log';

describe('change log helpers', () => {
  it('labels actions in Portuguese and keeps unknown ones', () => {
    expect(actionLabel('export')).toBe('Exportação');
    expect(actionLabel('medical_read')).toBe('Leitura de notas médicas');
    expect(actionLabel('xyz')).toBe('xyz');
  });

  it('summarises an update as the changed fields only', () => {
    const details = { old: { status: 'active', updated_at: '1', first_name: 'Ana' }, new: { status: 'injured', updated_at: '2', first_name: 'Ana' } };
    expect(summarize('update', details)).toBe('status: active → injured');
    expect(recordLabel({ old: null, new: { first_name: 'Ana', last_name: 'Um' } })).toBe('Ana Um');
  });

  it('summarises business events as JSON, truncated', () => {
    expect(summarize('export', { scope: 'all' })).toBe('{"scope":"all"}');
    expect(summarize('export', { s: 'x'.repeat(300) }, 20)).toHaveLength(20);
  });

  it('uses Lisbon midnight for the date filter, in winter and summer', () => {
    expect(lisbonStartOfDay('2026-01-15').toISOString()).toBe('2026-01-15T00:00:00.000Z');
    expect(lisbonStartOfDay('2026-07-15').toISOString()).toBe('2026-07-14T23:00:00.000Z');
    expect(lisbonEndOfDay('2026-07-15').toISOString()).toBe('2026-07-15T23:00:00.000Z');
    // DST starts 29/03/2026 at 01:00 UTC: that midnight is still WET.
    expect(lisbonStartOfDay('2026-03-29').toISOString()).toBe('2026-03-29T00:00:00.000Z');
    expect(lisbonEndOfDay('2026-03-29').toISOString()).toBe('2026-03-29T23:00:00.000Z');
    // DST ends 25/10/2026: midnight is WEST.
    expect(lisbonStartOfDay('2026-10-25').toISOString()).toBe('2026-10-24T23:00:00.000Z');
  });
});
