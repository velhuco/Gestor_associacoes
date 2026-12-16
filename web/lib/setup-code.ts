// The code the phone app reads on first launch (app/lib/config/setup_code.dart, decodeSetupCode):
// 'GA1.' + base64url(UTF-8 JSON {u, k, n}), no padding. Only public values go in it:
// the project URL and its publishable (anon) key — never a service key.

function base64url(bytes: Uint8Array): string {
  let bin = '';
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function setupCode(url: string, key: string, clubName: string): string {
  return 'GA1.' + base64url(new TextEncoder().encode(JSON.stringify({ u: url, k: key, n: clubName })));
}
