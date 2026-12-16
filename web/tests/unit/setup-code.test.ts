import { describe, expect, it } from 'vitest';
import { setupCode } from '../../lib/setup-code';

// Mirrors decodeSetupCode in app/lib/config/setup_code.dart: strip 'GA1.', base64url (padding optional), UTF-8 JSON.
function decode(code: string): unknown {
  expect(code.startsWith('GA1.')).toBe(true);
  const b64 = code.slice(4);
  expect(b64).toMatch(/^[A-Za-z0-9_-]+$/);
  return JSON.parse(Buffer.from(b64, 'base64url').toString('utf8'));
}

describe('setupCode', () => {
  it('decodes back to {u, k, n}', () => {
    expect(decode(setupCode('https://x.supabase.co', 'pk', 'Clube'))).toEqual({ u: 'https://x.supabase.co', k: 'pk', n: 'Clube' });
  });

  it('keeps accents and other non-ASCII characters in the club name (UTF-8)', () => {
    const n = 'Associação Desportiva São João — Ñ 🏊';
    expect(decode(setupCode('http://127.0.0.1:54321', 'sb_publishable_abc', n))).toEqual({ u: 'http://127.0.0.1:54321', k: 'sb_publishable_abc', n });
  });

  it('matches the exact encoding of a known value', () => {
    // base64url('{"u":"https://x.supabase.co","k":"pk","n":"Clube"}') without padding
    expect(setupCode('https://x.supabase.co', 'pk', 'Clube')).toBe(
      'GA1.' + Buffer.from('{"u":"https://x.supabase.co","k":"pk","n":"Clube"}').toString('base64url'));
  });
});
