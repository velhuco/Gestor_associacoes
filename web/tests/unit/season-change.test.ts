import { describe, expect, it } from 'vitest';
import { buildSeasonChange, defaultChecked, type PreviewRow } from '../../app/(panel)/mudancas-grupo/plan';

const row = (over: Partial<PreviewRow>): PreviewRow => ({
  athlete_id: 'a', athlete_name: 'Ana', current_group_id: 'g1', proposed_group_id: 'g2', age: 9,
  kind: 'move', exception_id: null, exception_reason: null, ...over,
});

describe('season change', () => {
  it('checks age moves by default and leaves exceptions and rows without a rule unchecked', () => {
    expect(defaultChecked(row({ kind: 'move' }))).toBe(true);
    expect(defaultChecked(row({ kind: 'exception', exception_id: 'e' }))).toBe(false);
    expect(defaultChecked(row({ kind: 'no_rule', proposed_group_id: null }))).toBe(false);
  });

  it('turns checked moves into moves and unchecked ones into keep exceptions with their reason', () => {
    const rows = [row({ athlete_id: 'a' }), row({ athlete_id: 'b', athlete_name: 'Bruno', proposed_group_id: 'g3' })];
    const r = buildSeasonChange(rows, { a: { checked: true, reason: '' }, b: { checked: false, reason: '  Ainda não está pronto ' } });
    expect(r).toEqual({
      ok: true,
      moves: [{ athlete_id: 'a', group_id: 'g2' }],
      newExceptions: [{ athlete_id: 'b', kind: 'keep', reason: 'Ainda não está pronto' }],
      endExceptions: [],
    });
  });

  it('asks for a reason when an age move is unchecked', () => {
    const r = buildSeasonChange([row({ athlete_name: 'Ana Um' })], { a: { checked: false, reason: ' ' } });
    expect(r).toEqual({ ok: false, missingReason: ['Ana Um'] });
  });

  it('an existing exception stays unless checked; checked, the athlete moves and the exception ends', () => {
    const rows = [row({ athlete_id: 'a', kind: 'exception', exception_id: 'e1' }), row({ athlete_id: 'b', kind: 'exception', exception_id: 'e2' })];
    const r = buildSeasonChange(rows, { a: { checked: true, reason: '' } });
    expect(r).toEqual({ ok: true, moves: [{ athlete_id: 'a', group_id: 'g2' }], newExceptions: [], endExceptions: ['e1'] });
  });

  it('ignores rows without an age rule', () => {
    const r = buildSeasonChange([row({ kind: 'no_rule', proposed_group_id: null })], { a: { checked: true, reason: '' } });
    expect(r).toEqual({ ok: true, moves: [], newExceptions: [], endExceptions: [] });
  });
});
