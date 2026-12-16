// Temporary passwords for coach accounts: shown once on screen, never emailed.
// No 0/O/1/l/I so they can be read aloud or copied by hand without mistakes.
export const TEMP_PASSWORD_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
const LENGTH = 12;
// Largest multiple of the alphabet size that fits in a byte: bytes at or above it are discarded
// so every symbol is equally likely (no modulo bias).
const LIMIT = 256 - (256 % TEMP_PASSWORD_ALPHABET.length);

export function generateTempPassword(): string {
  let out = '';
  const buf = new Uint8Array(32);
  while (out.length < LENGTH) {
    crypto.getRandomValues(buf);
    for (const b of buf) {
      if (b >= LIMIT) continue;
      out += TEMP_PASSWORD_ALPHABET[b % TEMP_PASSWORD_ALPHABET.length];
      if (out.length === LENGTH) break;
    }
  }
  return out;
}
