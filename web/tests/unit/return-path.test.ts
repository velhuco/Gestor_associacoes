import { describe, expect, it } from 'vitest';
import { safeReturnPath } from '@/lib/return-path';

describe('safeReturnPath', () => {
  it('keeps a panel path', () => expect(safeReturnPath('/atletas')).toBe('/atletas'));
  it('defaults to the dashboard', () => expect(safeReturnPath(null)).toBe('/painel'));
  it('refuses an absolute URL', () => expect(safeReturnPath('https://evil.example/x')).toBe('/painel'));
  it('refuses a protocol-relative URL', () => expect(safeReturnPath('//evil.example')).toBe('/painel'));
  it('refuses a backslash trick', () => expect(safeReturnPath('/\\evil.example')).toBe('/painel'));
  it('refuses looping back to sign-in', () => expect(safeReturnPath('/entrar/totp')).toBe('/painel'));
});
