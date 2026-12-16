import { describe, expect, it } from 'vitest';
import { canOpen, homeFor, navFor, panelRole } from '@/lib/access';

describe('panelRole', () => {
  it('admin and coach may use the panel', () => {
    expect(panelRole('admin')).toBe('admin');
    expect(panelRole('coach')).toBe('coach');
  });
  it('anything else may not', () => {
    expect(panelRole(undefined)).toBeNull();
    expect(panelRole('')).toBeNull();
    expect(panelRole('Admin')).toBeNull();
  });
});

describe('canOpen', () => {
  it('an admin opens everything', () => {
    for (const p of ['/painel', '/definicoes', '/exportar/ficheiro', '/atletas/novo', '/atletas/x']) expect(canOpen('admin', p)).toBe(true);
  });
  it('a coach opens the athletes and the training schedule', () => {
    for (const p of ['/atletas', '/atletas/0b9c1d2e-0000-4000-8000-000000000001', '/horario']) expect(canOpen('coach', p)).toBe(true);
  });
  it('a coach does not open the admin pages, nor what sits under them', () => {
    for (const p of ['/painel', '/treinadores', '/importar', '/exportar', '/exportar/ficheiro', '/exportar/copia',
      '/registo', '/mudancas-grupo', '/definicoes', '/atletas/novo']) expect(canOpen('coach', p)).toBe(false);
  });
  it('a lookalike path is not taken for an allowed one', () => {
    expect(canOpen('coach', '/atletasx')).toBe(false);
    expect(canOpen('coach', '/horario-admin')).toBe(false);
  });
  it('unknown paths are refused to coaches (allow-list)', () => expect(canOpen('coach', '/qualquer')).toBe(false));
});

describe('homeFor and navFor', () => {
  it('admins land on the dashboard, coaches on the athletes', () => {
    expect(homeFor('admin')).toBe('/painel');
    expect(homeFor('coach')).toBe('/atletas');
  });
  it('a coach sees only what they can open', () => {
    expect(navFor('coach').map((n) => n.href)).toEqual(['/atletas', '/horario']);
    expect(navFor('admin').length).toBe(9);
  });
});
