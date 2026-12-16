import { describe, expect, it } from 'vitest';
import { formatAges, parseAgeRange, validateAges } from '@/app/(panel)/treinadores/ages';

describe('parseAgeRange', () => {
  it('reads a canonical int4range', () => expect(parseAgeRange('[6,9)')).toEqual({ min: 6, max: 8 }));
  it('reads an inclusive upper bound', () => expect(parseAgeRange('[14,19]')).toEqual({ min: 14, max: 19 }));
  it('returns null for no rule or an empty range', () => {
    expect(parseAgeRange(null)).toBeNull();
    expect(parseAgeRange('empty')).toBeNull();
  });
});

describe('formatAges', () => {
  it('shows min–max', () => expect(formatAges('[6,9)')).toBe('6–8'));
  it('shows a single age', () => expect(formatAges('[7,8)')).toBe('7'));
  it('shows a dash without a rule', () => expect(formatAges(null)).toBe('—'));
});

describe('validateAges', () => {
  it('builds a half-open range', () => expect(validateAges('6', '8')).toEqual({ range: '[6,9)' }));
  it('allows one age', () => expect(validateAges('7', '7')).toEqual({ range: '[7,8)' }));
  it('clears the rule when both are empty', () => expect(validateAges(' ', '')).toEqual({ range: null }));
  it('needs both ages', () => expect(validateAges('6', '')).toEqual({ error: 'Indique a idade mínima e a máxima, ou deixe as duas vazias.' }));
  it('refuses non-integers and out-of-range ages', () => {
    const error = 'As idades têm de ser números inteiros entre 0 e 99.';
    expect(validateAges('6.5', '8')).toEqual({ error });
    expect(validateAges('-1', '8')).toEqual({ error });
    expect(validateAges('6', '100')).toEqual({ error });
  });
  it('refuses min > max', () => expect(validateAges('9', '8')).toEqual({ error: 'A idade mínima não pode ser maior do que a máxima.' }));
});
