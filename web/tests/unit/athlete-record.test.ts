import { describe, expect, it } from 'vitest';
import { currentSeason, fmtRate, summariseAttendance } from '../../lib/athlete-attendance';
import { athleteName, fmtDecimal, fmtPositions, fmtSeconds, fmtTestValue, isAnonymised } from '../../lib/athlete-format';
import { describeAudit, type AuditEntry } from '../../lib/athlete-history';
import { buildPatch, splitPatch, validatePatch } from '../../lib/athlete-patch';

describe('buildPatch', () => {
  const original = { first_name: 'Ana', last_name: 'Um', phone: '912000000', is_member: false, image_consent: null, nif: '111', group_id: 'g1' };

  it('keeps only the changed columns, with empty text as null', () => {
    const form = { first_name: 'Ana', last_name: 'Um', phone: ' 913000000 ', is_member: 'true', image_consent: '', nif: '' };
    expect(buildPatch(original, form)).toEqual({ phone: '913000000', is_member: true, nif: null });
  });

  it('ignores fields the form did not show and columns that are not editable', () => {
    expect(buildPatch(original, { group_id: 'g2', updated_by: 'x' })).toEqual({});
  });

  it('reads the three-state image consent', () => {
    expect(buildPatch(original, { image_consent: 'false' })).toEqual({ image_consent: false });
    expect(buildPatch({ image_consent: true }, { image_consent: '' })).toEqual({ image_consent: null });
  });
});

describe('validatePatch', () => {
  it('refuses unknown columns, missing names, bad dates and bad postcodes', () => {
    expect(validatePatch({ phone: '9' })).toBeNull();
    expect(validatePatch({ group_id: 'x' })).toBe('Campo desconhecido: group_id');
    expect(validatePatch({ first_name: null })).toBe('Nome é obrigatório.');
    expect(validatePatch({ licence_expiry: '2026-13-40' })).toBe('Data inválida em Validade da licença.');
    expect(validatePatch({ postal_code: '3500' })).toBeNull();
    expect(validatePatch({ postal_code: '35001' })).toBe('Código postal inválido (use 0000-000).');
    expect(validatePatch({ email: 'semarroba' })).toBe('Email inválido.');
    expect(validatePatch({ status: 'morto' })).toBe('Valor inválido em Estado.');
  });
});

describe('splitPatch', () => {
  it('sends private columns to athlete_private', () => {
    expect(splitPatch({ phone: '1', nif: '2', address: null })).toEqual({ athlete: { phone: '1' }, priv: { nif: '2', address: null } });
  });
});

describe('attendance', () => {
  it('counts presence and races over every mark', () => {
    const s = summariseAttendance([
      { status: 'present' }, { status: 'present' }, { status: 'race' }, { status: 'absent' }, { status: 'excused' },
    ]);
    expect(s).toEqual({ present: 2, absent: 1, excused: 1, race: 1, total: 5, rate: 0.6 });
    expect(fmtRate(s.rate)).toBe('60%');
    expect(summariseAttendance([]).rate).toBeNull();
    expect(fmtRate(null)).toBe('—');
  });

  it('picks the season in force', () => {
    const seasons = [{ name: '2027', change_date: '2027-01-01' }, { name: '2026/27', change_date: '2026-09-01' }];
    expect(currentSeason(seasons, '2026-12-11')).toEqual({ name: '2026/27', from: '2026-09-01', to: '2027-01-01' });
    expect(currentSeason(seasons, '2027-03-01')).toEqual({ name: '2027', from: '2027-01-01', to: null });
    expect(currentSeason(seasons, '2026-01-01')).toBeNull();
  });
});

describe('formatting', () => {
  it('formats times, decimals, test values and positions', () => {
    expect(fmtSeconds(1930)).toBe('32:10');
    expect(fmtSeconds(41.2)).toBe('0:41.2');
    expect(fmtSeconds(3725)).toBe('1:02:05');
    expect(fmtSeconds(null)).toBe('—');
    expect(fmtDecimal(42)).toBe('42,0');
    expect(fmtDecimal('18.24')).toBe('18,2');
    expect(fmtTestValue(242, 'time')).toBe('4:02');
    expect(fmtTestValue(12.5, 'distance')).toBe('12,5 m');
    expect(fmtPositions(7, 3)).toBe('7.º / 3.º esc.');
    expect(fmtPositions(null, null)).toBe('—');
  });

  it('shows anonymised records as "Anónimo"', () => {
    const id = '1234abcd-0000-0000-0000-000000000000';
    expect(isAnonymised({ id, first_name: 'Anonimizado', last_name: '1234abcd' })).toBe(true);
    expect(athleteName({ id, first_name: 'Anonimizado', last_name: '1234abcd' })).toBe('Anónimo');
    expect(athleteName({ id, first_name: 'Ana', last_name: 'Um' })).toBe('Ana Um');
  });
});

describe('describeAudit', () => {
  const ctx = { groupName: (id: string) => ({ g1: 'Formação', g2: 'Iniciação 1' } as Record<string, string>)[id] };
  const entry = (p: Partial<AuditEntry>): AuditEntry =>
    ({ id: 1, at: '2026-12-11T10:00:00Z', actor: null, action: 'update', table_name: 'athletes', row_id: 'a', details: null, ...p });

  it('lists changed athlete fields with labels and pt-PT values', () => {
    const item = describeAudit(entry({
      details: {
        old: { phone: '912', licence_expiry: '2026-12-31', status: 'active', updated_at: 'x', is_member: false },
        new: { phone: '913', licence_expiry: '2027-12-31', status: 'injured', updated_at: 'y', is_member: true },
      },
    }), ctx);
    expect(item).toEqual({
      title: 'Dados alterados',
      lines: ['Estado: Ativo → Lesionado', 'Sócio: Não → Sim', 'Validade da licença: 31/12/2026 → 31/12/2027', 'Contacto principal: 912 → 913'],
    });
  });

  it('skips updates that change nothing visible and hides values after anonymisation', () => {
    expect(describeAudit(entry({ details: { old: { updated_at: 'x' }, new: { updated_at: 'y' } } }), ctx)).toBeNull();
    expect(describeAudit(entry({ details: { old: { phone: '912' }, new: { phone: null } } }), { ...ctx, hideValues: true }))
      .toEqual({ title: 'Dados alterados', lines: ['Contacto principal'] });
  });

  it('describes events', () => {
    expect(describeAudit(entry({ action: 'move', table_name: null, details: { group_id: 'g2', reason: 'Idade' } }), ctx))
      .toEqual({ title: 'Mudança de grupo para Iniciação 1', lines: ['Motivo: Idade'] });
    expect(describeAudit(entry({ action: 'medical_read', table_name: null }), ctx)?.title).toBe('Notas médicas consultadas');
    expect(describeAudit(entry({ action: 'anonymise', table_name: null }), ctx)?.title).toBe('Ficha anonimizada');
    expect(describeAudit(entry({ action: 'insert' }), ctx)?.title).toBe('Ficha criada');
    expect(describeAudit(entry({ table_name: 'athlete_medical' }), ctx)?.title).toBe('Notas médicas alteradas');
    expect(describeAudit(entry({ action: 'insert', table_name: 'attendance' }), ctx)).toBeNull();
    expect(describeAudit(entry({ table_name: 'athlete_private', details: { old: { nif: '1' }, new: { nif: '2' } } }), ctx))
      .toEqual({ title: 'Dados privados alterados', lines: ['NIF: 1 → 2'] });
  });
});
