import { createClient, SupabaseClient } from "npm:@supabase/supabase-js@2.88.0";

const url = () => Deno.env.get("SUPABASE_URL")!;
const anonKey = () => Deno.env.get("SUPABASE_ANON_KEY")!;
const serviceKey = () => Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const noSession = { auth: { persistSession: false, autoRefreshToken: false } };

export const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

export function bearer(req: Request): string | null {
  const h = req.headers.get("authorization") ?? "";
  return h.toLowerCase().startsWith("bearer ") ? h.slice(7) : null;
}

/** Client acting as the caller: RLS applies. */
export function clientForRequest(req: Request): SupabaseClient {
  return createClient(url(), anonKey(), {
    ...noSession,
    global: { headers: { Authorization: req.headers.get("authorization") ?? "" } },
  });
}

export function serviceClient(): SupabaseClient {
  return createClient(url(), serviceKey(), noSession);
}

export function claims(token: string): Record<string, unknown> {
  const p = token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
  return JSON.parse(atob(p + "=".repeat((4 - (p.length % 4)) % 4)));
}

/** Throws a 403 Response unless the caller is an active admin with a TOTP-verified (aal2) session. */
export async function requireAdmin(req: Request): Promise<{ userId: string }> {
  const token = bearer(req);
  const deny = json({ error: "Apenas o administrador (com 2FA)" }, 403);
  if (!token) throw deny;
  const svc = serviceClient();
  const { data, error } = await svc.auth.getUser(token); // verifies the token
  if (error || !data.user) throw deny;
  if (claims(token).aal !== "aal2") throw deny;
  const { data: p } = await svc.from("profiles").select("role, active").eq("id", data.user.id).single();
  if (!p || p.role !== "admin" || !p.active) throw deny;
  return { userId: data.user.id };
}
