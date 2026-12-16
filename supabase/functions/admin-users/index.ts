// Admin-only coach account management. No email is ever sent: the admin hands over the temporary password.
import { json, requireAdmin, serviceClient } from "../_shared/supabase.ts";

const isUuid = (v: unknown) => typeof v === "string" && /^[0-9a-f-]{36}$/i.test(v);
const okPassword = (v: unknown) => typeof v === "string" && v.length >= 10;

export async function handler(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Método não suportado" }, 405);
  let actor: string;
  try {
    ({ userId: actor } = await requireAdmin(req));
  } catch (r) {
    if (r instanceof Response) return r;
    throw r;
  }
  let b: Record<string, unknown>;
  try {
    b = await req.json();
  } catch {
    return json({ error: "JSON inválido" }, 400);
  }
  const svc = serviceClient();
  const log = (action: string, details: Record<string, unknown>) =>
    svc.rpc("log_event", { p_action: action, p_details: { ...details, actor } });

  switch (b.action) {
    case "create": {
      const { email, full_name, role, temp_password } = b;
      const group_ids = (b.group_ids ?? []) as unknown[];
      if (typeof email !== "string" || !email.includes("@")) return json({ error: "Email inválido" }, 400);
      if (role !== "coach" && role !== "admin") return json({ error: "Papel inválido" }, 400);
      if (!okPassword(temp_password)) return json({ error: "Palavra-passe temporária: mínimo 10 caracteres" }, 400);
      if (!Array.isArray(group_ids) || !group_ids.every(isUuid)) return json({ error: "Grupos inválidos" }, 400);
      const { data, error } = await svc.auth.admin.createUser({
        email, password: temp_password as string, email_confirm: true,
        app_metadata: { role }, user_metadata: { full_name },
      });
      if (error || !data.user) return json({ error: error?.message ?? "Falha ao criar" }, 400);
      const id = data.user.id;
      await svc.from("profiles").update({ must_change_password: true, full_name, role }).eq("id", id);
      if (group_ids.length) {
        const { error: ge } = await svc.from("coach_groups").insert(group_ids.map((g) => ({ coach_id: id, group_id: g })));
        if (ge) {
          await svc.auth.admin.deleteUser(id);
          return json({ error: ge.message }, 400);
        }
      }
      await log("user_created", { user_id: id, role, group_ids });
      return json({ user_id: id });
    }
    case "disable": {
      if (!isUuid(b.user_id)) return json({ error: "user_id inválido" }, 400);
      if (b.user_id === actor) return json({ error: "Não se pode desativar a si próprio" }, 400);
      const id = b.user_id as string;
      await svc.from("profiles").update({ active: false }).eq("id", id);
      const { error } = await svc.auth.admin.updateUserById(id, { ban_duration: "876000h" });
      if (error) return json({ error: error.message }, 400);
      await svc.rpc("revoke_user_sessions", { p_user: id });
      await log("user_disabled", { user_id: id });
      return json({ ok: true });
    }
    case "enable": {
      if (!isUuid(b.user_id)) return json({ error: "user_id inválido" }, 400);
      const id = b.user_id as string;
      const { error } = await svc.auth.admin.updateUserById(id, { ban_duration: "none" });
      if (error) return json({ error: error.message }, 400);
      await svc.from("profiles").update({ active: true }).eq("id", id);
      await log("user_enabled", { user_id: id });
      return json({ ok: true });
    }
    case "reset_password": {
      if (!isUuid(b.user_id)) return json({ error: "user_id inválido" }, 400);
      if (!okPassword(b.temp_password)) return json({ error: "Palavra-passe temporária: mínimo 10 caracteres" }, 400);
      const id = b.user_id as string;
      const { error } = await svc.auth.admin.updateUserById(id, { password: b.temp_password as string });
      if (error) return json({ error: error.message }, 400);
      await svc.from("profiles").update({ must_change_password: true }).eq("id", id);
      await svc.rpc("revoke_user_sessions", { p_user: id });
      await log("password_reset", { user_id: id });
      return json({ ok: true });
    }
    default:
      return json({ error: "Ação desconhecida" }, 400);
  }
}

Deno.serve(handler);
