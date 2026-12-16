// Shared helpers for Edge Function integration tests against the local stack (`npx supabase start`).
import { createClient, SupabaseClient } from "npm:@supabase/supabase-js@2.88.0";

const env = (k: string, fallback?: string) => Deno.env.get(k) ?? fallback ?? (() => { throw new Error(`env ${k}`); })();
export const API_URL = env("API_URL", "http://127.0.0.1:54321");
export const ANON_KEY = env("ANON_KEY");
export const SERVICE_ROLE_KEY = env("SERVICE_ROLE_KEY");
const opts = { auth: { persistSession: false, autoRefreshToken: false } };

export const anon = (): SupabaseClient => createClient(API_URL, ANON_KEY, opts);
export const service = (): SupabaseClient => createClient(API_URL, SERVICE_ROLE_KEY, opts);

export async function fn(name: string, token: string, body: unknown) {
  const r = await fetch(`${API_URL}/functions/v1/${name}`, {
    method: "POST",
    headers: { authorization: `Bearer ${token}`, "content-type": "application/json", apikey: ANON_KEY },
    body: JSON.stringify(body),
  });
  return { status: r.status, body: await r.json().catch(() => null) };
}

function base32(s: string): Uint8Array<ArrayBuffer> {
  const a = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
  let bits = "";
  for (const c of s.replace(/=+$/, "").toUpperCase()) bits += a.indexOf(c).toString(2).padStart(5, "0");
  return new Uint8Array(bits.match(/.{8}/g)!.map((b) => parseInt(b, 2)));
}

export async function totp(secret: string, t = Date.now()): Promise<string> {
  const counter = new DataView(new ArrayBuffer(8));
  counter.setBigUint64(0, BigInt(Math.floor(t / 30000)));
  const key = await crypto.subtle.importKey("raw", base32(secret), { name: "HMAC", hash: "SHA-1" }, false, ["sign"]);
  const h = new Uint8Array(await crypto.subtle.sign("HMAC", key, counter.buffer));
  const o = h[19] & 0xf;
  const n = ((h[o] & 0x7f) << 24) | (h[o + 1] << 16) | (h[o + 2] << 8) | h[o + 3];
  return String(n % 1_000_000).padStart(6, "0");
}

/** Create a user via the admin API and return an aal1 session client. */
export async function newUser(role: "admin" | "coach", password = "Passw0rd-local") {
  const email = `${role}-${crypto.randomUUID().slice(0, 8)}@test.local`;
  const { data, error } = await service().auth.admin.createUser({ email, password, email_confirm: true, app_metadata: { role } });
  if (error) throw error;
  const c = anon();
  const s = await c.auth.signInWithPassword({ email, password });
  if (s.error) throw s.error;
  return { id: data.user!.id, email, password, client: c, token: s.data.session!.access_token };
}

/** Enrol and verify TOTP so the session becomes aal2; returns the aal2 access token. */
export async function elevate(c: SupabaseClient): Promise<string> {
  const e = await c.auth.mfa.enroll({ factorType: "totp" });
  if (e.error) throw e.error;
  const v = await c.auth.mfa.challengeAndVerify({ factorId: e.data.id, code: await totp(e.data.totp.secret) });
  if (v.error) throw v.error;
  return v.data.access_token;
}
