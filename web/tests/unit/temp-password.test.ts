import { describe, expect, it, vi } from 'vitest';
import { generateTempPassword, TEMP_PASSWORD_ALPHABET } from '@/lib/temp-password';

describe('generateTempPassword', () => {
  it('has 12 characters from the unambiguous alphabet', () => {
    const p = generateTempPassword();
    expect(p).toHaveLength(12);
    expect(p).toMatch(/^[A-HJ-NP-Za-km-z2-9]{12}$/);
  });

  it('gives 1,000 distinct values in 1,000 calls', () => {
    const seen = new Set(Array.from({ length: 1000 }, generateTempPassword));
    expect(seen.size).toBe(1000);
  });

  it('never uses 0, O, 1, l or I', () => {
    expect(TEMP_PASSWORD_ALPHABET).toBe('ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789');
    expect(TEMP_PASSWORD_ALPHABET).toHaveLength(54);
    const all = Array.from({ length: 200 }, generateTempPassword).join('');
    expect(all).not.toMatch(/[0O1lI]/);
  });

  it('rejects random bytes that would skew the distribution', () => {
    // 54 symbols: bytes >= 216 (4 × 54) must be discarded, not folded with %.
    const queue = [255, 216, 0, ...Array(11).fill(53)];
    const spy = vi.spyOn(crypto, 'getRandomValues').mockImplementation(<T extends ArrayBufferView | null>(arr: T): T => {
      const a = arr as unknown as Uint8Array;
      for (let i = 0; i < a.length; i++) a[i] = queue.length ? queue.shift()! : 0;
      return arr;
    });
    try {
      expect(generateTempPassword()).toBe('A' + '9'.repeat(11));
    } finally {
      spy.mockRestore();
    }
  });
});
