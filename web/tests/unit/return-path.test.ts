import { describe, expect, it } from 'vitest';
import { returnTarget, safeReturnPath } from '@/lib/return-path';

describe('safeReturnPath', () => {
  it('keeps a panel path', () => expect(safeReturnPath('/atletas')).toBe('/atletas'));
  it('defaults to the dashboard', () => expect(safeReturnPath(null)).toBe('/painel'));
  it('refuses an absolute URL', () => expect(safeReturnPath('https://evil.example/x')).toBe('/painel'));
  it('refuses a protocol-relative URL', () => expect(safeReturnPath('//evil.example')).toBe('/painel'));
  it('refuses a backslash trick', () => expect(safeReturnPath('/\\evil.example')).toBe('/painel'));
  it('refuses a tab hidden between the slashes', () => expect(safeReturnPath('/\t/evil.example')).toBe('/painel'));
  it('refuses a newline hidden between the slashes', () => expect(safeReturnPath('/\n/evil.example')).toBe('/painel'));
  it('refuses a backslash after a tab', () => expect(safeReturnPath('/\t\\evil.example')).toBe('/painel'));
  it('refuses looping back to sign-in', () => expect(safeReturnPath('/entrar/totp')).toBe('/painel'));
});

describe('returnTarget', () => {
  it('keeps the query string', () => expect(returnTarget('/atletas', '?grupo=g1&q=jo')).toBe('/atletas?grupo=g1&q=jo'));
  it('works without a query', () => expect(returnTarget('/horario', '')).toBe('/horario'));
  it('keeps a query that survives safeReturnPath', () =>
    expect(safeReturnPath(returnTarget('/atletas', '?alertas=1'))).toBe('/atletas?alertas=1'));
});
