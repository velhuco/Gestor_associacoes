import { describe, expect, it } from 'vitest';
import { parseTestValue, secondsToInput, valueToInput, validateAssessment, validateRace, validateTestResult, type RaceInput } from '@/lib/results';

const TODAY = '2026-12-18';

describe('parseTestValue (same rules as SQL parse_test_value and the app)', () => {
  it('times: seconds, m:ss, h:mm:ss, with a comma or a dot for tenths', () => {
    expect(parseTestValue('65.3', 'time')).toBe(65.3);
    expect(parseTestValue('1:05,3', 'time')).toBe(65.3);
    expect(parseTestValue(' 1:02:03 ', 'time')).toBe(3723);
  });
  it('times: seconds or minutes from 60 are refused, so is text', () => {
    expect(parseTestValue('1:60', 'time')).toBeNull();
    expect(parseTestValue('1:60:00', 'time')).toBeNull();
    expect(parseTestValue('abc', 'time')).toBeNull();
    expect(parseTestValue('', 'time')).toBeNull();
  });
  it('other units: a number with either separator', () => {
    expect(parseTestValue('12,5', 'distance')).toBe(12.5);
    expect(parseTestValue('30', 'reps')).toBe(30);
    expect(parseTestValue('1:05', 'points')).toBeNull();
  });
});

describe('back to the text a coach typed', () => {
  it('seconds keep every decimal', () => {
    expect(secondsToInput(65.25)).toBe('1:05,25');
    expect(secondsToInput(3723)).toBe('1:02:03');
    expect(secondsToInput(41)).toBe('0:41');
    expect(secondsToInput(null)).toBe('');
  });
  it('a value round-trips through the parser', () => {
    for (const v of [65.3, 3723, 0.5, 599.99]) expect(parseTestValue(secondsToInput(v), 'time')).toBe(v);
    expect(valueToInput(12.5, 'distance')).toBe('12,5');
    expect(valueToInput(65.3, 'time')).toBe('1:05,3');
  });
});

const race = (p: Partial<RaceInput> = {}): RaceInput => ({
  date: '2026-11-08', eventName: 'Triatlo Jovem de Viseu', distance: '', category: '',
  overall: '24:31', swim: '', t1: '', bike: '', t2: '', run: '', positionOverall: '', positionCategory: '', ...p,
});

describe('validateRace', () => {
  it('a race with a name, a date and a time is fine', () => {
    const r = validateRace(race(), TODAY);
    expect(r.errors).toEqual({});
    expect(r.row).toMatchObject({ date: '2026-11-08', event_name: 'Triatlo Jovem de Viseu', overall_seconds: 1471, swim_seconds: null, position_overall: null });
  });
  it('needs the event name and a date not in the future', () => {
    expect(validateRace(race({ eventName: '  ' }), TODAY).errors.eventName).toBeTruthy();
    expect(validateRace(race({ date: '' }), TODAY).errors.date).toBeTruthy();
    expect(validateRace(race({ date: '2026-12-19' }), TODAY).errors.date).toBe('A data não pode ser no futuro.');
  });
  it('each time must read as a time', () => {
    const r = validateRace(race({ swim: '5:7x', t1: '0:61' }), TODAY);
    expect(Object.keys(r.errors).sort()).toEqual(['swim', 't1']);
  });
  it('positions are whole numbers from 1', () => {
    expect(validateRace(race({ positionOverall: '0' }), TODAY).errors.positionOverall).toBeTruthy();
    expect(validateRace(race({ positionCategory: '2,5' }), TODAY).errors.positionCategory).toBeTruthy();
    expect(validateRace(race({ positionOverall: '7', positionCategory: '3' }), TODAY).row).toMatchObject({ position_overall: 7, position_category: 3 });
  });
  it('blank text fields are saved as empty (null)', () => {
    expect(validateRace(race({ distance: ' Super Sprint ', category: '' }), TODAY).row).toMatchObject({ distance: 'Super Sprint', category: null });
  });
});

describe('validateTestResult', () => {
  it('needs a test, a date and a value in the test unit', () => {
    expect(validateTestResult({ testId: '', date: '2026-12-01', value: '1:05' }, 'time', TODAY).errors.testId).toBeTruthy();
    expect(validateTestResult({ testId: 't', date: '2026-12-01', value: '1:65' }, 'time', TODAY).errors.value).toBe('Formato: m:ss,d');
    expect(validateTestResult({ testId: 't', date: '2026-12-01', value: 'x' }, 'reps', TODAY).errors.value).toBe('Formato: número (ex.: 12,5)');
    expect(validateTestResult({ testId: 't', date: '2027-01-01', value: '3' }, 'reps', TODAY).errors.date).toBeTruthy();
    expect(validateTestResult({ testId: 't', date: '2026-12-01', value: '1:05,3' }, 'time', TODAY)).toEqual({ errors: {}, value: 65.3 });
  });
});

describe('validateAssessment', () => {
  it('a segment of the four, a score 1 to 5, a date', () => {
    expect(validateAssessment({ date: '2026-12-01', segment: 'natacao', score: 4 }, TODAY).errors).toEqual({});
    expect(validateAssessment({ date: '2026-12-01', segment: 'outro', score: 4 }, TODAY).errors.segment).toBeTruthy();
    expect(validateAssessment({ date: '2026-12-01', segment: 'corrida', score: 6 }, TODAY).errors.score).toBeTruthy();
    expect(validateAssessment({ date: '2026-12-01', segment: 'corrida', score: 0 }, TODAY).errors.score).toBeTruthy();
  });
});
