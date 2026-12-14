import { describe, expect, it } from 'vitest';
import { lisbonToday, parsePtNumber, validateMeasurement } from '@/lib/measurement';

const today = '2026-12-14';
const ok = { date: '2026-12-10', weightKg: 42.5, heightCm: 152, sittingHeightCm: 78.5, legLengthCm: null, alavancaManual: null };

describe('parsePtNumber', () => {
  it('reads a comma decimal', () => expect(parsePtNumber('42,5')).toBe(42.5));
  it('reads a dot decimal', () => expect(parsePtNumber(' 42.5 ')).toBe(42.5));
  it('blank is null', () => expect(parsePtNumber('  ')).toBeNull());
  it('text is NaN', () => expect(parsePtNumber('abc')).toBeNaN());
});

describe('validateMeasurement', () => {
  it('accepts a normal measurement', () => expect(validateMeasurement(ok, today)).toEqual({}));
  it('refuses a future date', () => expect(validateMeasurement({ ...ok, date: '2026-12-15' }, today).date).toBe('A data não pode ser futura'));
  it('refuses a missing date', () => expect(validateMeasurement({ ...ok, date: '' }, today).date).toBe('Indique a data'));
  it('refuses weight out of range', () => expect(validateMeasurement({ ...ok, weightKg: 250 }, today).weight).toBe('Peso fora do intervalo'));
  it('refuses height out of range', () => expect(validateMeasurement({ ...ok, heightCm: 50 }, today).height).toBe('Altura fora do intervalo'));
  it('refuses text typed as a number', () => expect(validateMeasurement({ ...ok, weightKg: NaN }, today).weight).toBe('Peso fora do intervalo'));
  it('sitting height must be below height', () =>
    expect(validateMeasurement({ ...ok, sittingHeightCm: 120, heightCm: 110 }, today).sitting).toBe('Tem de ser menor que a altura'));
  it('leg must be below height', () =>
    expect(validateMeasurement({ ...ok, legLengthCm: 125, heightCm: 120 }, today).leg).toBe('Tem de ser menor que a altura'));
  it('needs at least one value', () =>
    expect(validateMeasurement({ date: '2026-12-10', weightKg: null, heightCm: null, sittingHeightCm: null, legLengthCm: null, alavancaManual: null }, today).form)
      .toBe('Indique pelo menos um valor'));
  it('a manual lever alone is enough', () =>
    expect(validateMeasurement({ date: '2026-12-10', weightKg: null, heightCm: null, sittingHeightCm: null, legLengthCm: null, alavancaManual: 92 }, today)).toEqual({}));
  it('refuses a manual lever that is not a number', () =>
    expect(validateMeasurement({ ...ok, alavancaManual: NaN }, today).alavanca).toBe('Valor inválido'));
});

describe('lisbonToday', () => {
  it('uses the Lisbon calendar day', () => expect(lisbonToday(new Date('2026-12-14T23:30:00Z'))).toBe('2026-12-14'));
  it('rolls over at Lisbon midnight in summer', () => expect(lisbonToday(new Date('2026-07-14T23:30:00Z'))).toBe('2026-07-15'));
});
