// Excel export of the whole club (or the caller's groups). Never gated by edition.
import { bearer, claims, clientForRequest, json, serviceClient } from "../_shared/supabase.ts";
import { buildWorkbook } from "../_shared/workbook.ts";
import { loadExportData, type Scope } from "./load.ts";

const XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
const slug = (s: string) => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");

export async function handler(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Método não suportado" }, 405);
  const body = await req.json().catch(() => ({}));
  const scope = body.scope as Scope;
  if (!["all", "own", "template"].includes(scope)) return json({ error: "Âmbito inválido" }, 400);

  const svc = serviceClient();
  const cronHeader = req.headers.get("x-cron-secret");
  if (cronHeader !== null) return cronDump(cronHeader, scope);

  const token = bearer(req);
  const { data: u } = token ? await svc.auth.getUser(token) : { data: { user: null } };
  if (!u.user) return json({ error: "Sessão inválida" }, 401);
  const [{ data: prof }, { data: settings }] = await Promise.all([
    svc.from("profiles").select("role, active, full_name, email").eq("id", u.user.id).single(),
    svc.from("club_settings").select("club_name, group_mode").single(),
  ]);
  if (!prof?.active) return json({ error: "Conta inativa" }, 403);
  const aal = claims(token!).aal;
  const isAdmin = prof.role === "admin" && aal === "aal2";
  if (scope === "all" && !isAdmin && settings?.group_mode !== "open") return json({ error: "Só pode exportar os seus grupos" }, 403);

  const { data: cg } = await svc.from("coach_groups").select("group_id").eq("coach_id", u.user.id);
  const data = await loadExportData(clientForRequest(req), scope, (cg ?? []).map((x) => x.group_id), prof.full_name ?? prof.email);
  const bytes = await buildWorkbook(data);
  await clientForRequest(req).rpc("log_event", { p_action: "export", p_details: { scope } });
  const file = `${slug(settings?.club_name ?? "clube")}-${scope}-${new Date().toISOString().slice(0, 10)}.xlsx`;
  return new Response(bytes, { headers: { "content-type": XLSX, "content-disposition": `attachment; filename="${file}"` } });
}

const KEEP = 12;

/** Weekly dump: whole club with the service client, stored in exports/weekly/, keeping the newest 12. */
async function cronDump(secret: string, scope: Scope): Promise<Response> {
  // Vault ('cron_secret') is the source of truth; CRON_SECRET env is a fallback for local dev.
  const svc = serviceClient();
  const env = Deno.env.get("CRON_SECRET") ?? "";
  const ok = (env !== "" && secret === env) ||
    (secret.length > 0 && (await svc.rpc("check_cron_secret", { p_secret: secret })).data === true);
  if (!ok) return json({ error: "Não autorizado" }, 401);
  if (scope !== "all") return json({ error: "Âmbito inválido" }, 400);
  const bytes = await buildWorkbook(await loadExportData(svc, "all", [], "automático (semanal)"));
  const path = `weekly/${new Date().toISOString().slice(0, 10)}.xlsx`;
  const up = await svc.storage.from("exports").upload(path, bytes, { contentType: XLSX, upsert: true });
  if (up.error) return json({ error: up.error.message }, 500);
  const { data: files } = await svc.storage.from("exports").list("weekly", { limit: 1000, sortBy: { column: "name", order: "desc" } });
  const old = (files ?? []).map((f) => f.name).filter((n) => n.endsWith(".xlsx")).sort().reverse().slice(KEEP);
  if (old.length) await svc.storage.from("exports").remove(old.map((n) => `weekly/${n}`));
  await svc.rpc("log_event", { p_action: "export", p_details: { scope: "all", mode: "cron", path, removed: old.length } });
  return json({ path });
}

Deno.serve(handler);
