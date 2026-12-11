// Excel export of the whole club (or the caller's groups). Never gated by edition.
import { bearer, claims, clientForRequest, json, serviceClient } from "../_shared/supabase.ts";
import { buildWorkbook } from "../_shared/workbook.ts";
import { loadExportData, type Scope } from "./load.ts";

const XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
const slug = (s: string) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");

export async function handler(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Método não suportado" }, 405);
  const body = await req.json().catch(() => ({}));
  const scope = body.scope as Scope;
  if (!["all", "own", "template"].includes(scope)) return json({ error: "Âmbito inválido" }, 400);

  const token = bearer(req);
  const svc = serviceClient();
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

Deno.serve(handler);
