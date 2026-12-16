import { describe, expect, it } from 'vitest';
import { escalaoFor, parseIntRange } from '../../lib/escalao';
import { type AthleteRow, filterAthletes, fold, parseFilters } from '../../lib/athletes-filter';

const row = (p: Partial<AthleteRow>): AthleteRow => ({
  id: crypto.randomUUID(), first_name: 'A', last_name: 'B', date_of_birth: null, group_id: 'g1', status: 'active',
  is_member: false, in_school: true, ftp_licence: null, membership_number: null, licence_expiry: null, medical_exam_expiry: null, ...p,
});

describe('fold', () => {
  it('drops accents and case', () => {
    expect(fold('João Simões')).toBe('joao simoes');
    expect(fold('  ÇÃO ')).toBe('cao');
  });
});

describe('parseFilters', () => {
  it('reads the query string with safe defaults', () => {
    expect(parseFilters({})).toEqual({ q: '', grupo: '', tipo: '', estado: '', alertas: false });
    expect(parseFilters({ q: ' joao ', grupo: 'g1', tipo: 'socios', estado: 'injured', alertas: '1' }))
      .toEqual({ q: 'joao', grupo: 'g1', tipo: 'socios', estado: 'injured', alertas: true });
    expect(parseFilters({ tipo: 'x', estado: 'drop table' })).toMatchObject({ tipo: '', estado: '' });
  });
});

describe('filterAthletes', () => {
  const joao = row({ first_name: 'João', last_name: 'Simões', ftp_licence: '12345' });
  const maria = row({ first_name: 'Maria', last_name: 'Albuquerque', group_id: 'g2', status: 'injured', membership_number: '77' });
  const socio = row({ first_name: 'Sócio', last_name: 'Adulto', group_id: null, in_school: false, is_member: true });
  const both = row({ first_name: 'Rui', last_name: 'Duplo', is_member: true });
  const all = [joao, maria, socio, both];
  const f = (over: Partial<ReturnType<typeof parseFilters>>, alerts = new Set<string>()) =>
    filterAthletes(all, { ...parseFilters({}), ...over }, alerts).map((a) => a.first_name);

  it('search ignores accents and matches licence or membership number', () => {
    expect(f({ q: 'joao' })).toEqual(['João']);
    expect(f({ q: 'SIMOES' })).toEqual(['João']);
    expect(f({ q: '12345' })).toEqual(['João']);
    expect(f({ q: '77' })).toEqual(['Maria']);
  });
  it('filters by group, including members without a group', () => {
    expect(f({ grupo: 'g2' })).toEqual(['Maria']);
    expect(f({ grupo: 'sem' })).toEqual(['Sócio']);
  });
  it('filters by member / school', () => {
    expect(f({ tipo: 'escola' })).toEqual(['João', 'Maria', 'Rui']);
    expect(f({ tipo: 'socios' })).toEqual(['Sócio', 'Rui']);
    expect(f({ tipo: 'ambos' })).toEqual(['Rui']);
  });
  it('filters by status and by alerts', () => {
    expect(f({ estado: 'injured' })).toEqual(['Maria']);
    expect(f({ alertas: true }, new Set([socio.id]))).toEqual(['Sócio']);
  });
});

describe('escalão', () => {
  it('parses Postgres int4range text', () => {
    expect(parseIntRange('[7,9)')).toEqual([7, 9]);
    expect(parseIntRange('[20,)')).toEqual([20, Infinity]);
  });
  it('uses the age reached in the season year', () => {
    const esc = [{ name: 'Benjamins', ages: '[8,10)' }, { name: 'Infantis', ages: '[10,12)' }];
    expect(escalaoFor('2017-12-31', 2026, esc)).toBe('Benjamins');
    expect(escalaoFor('2016-01-01', 2026, esc)).toBe('Infantis');
    expect(escalaoFor(null, 2026, esc)).toBeNull();
    expect(escalaoFor('1980-05-05', 2026, esc)).toBeNull();
  });
});
