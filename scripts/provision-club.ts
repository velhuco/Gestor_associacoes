// Sets up (or re-applies) one club installation from clubs/<slug>.json. Idempotent; uses the service role.
// deno run -A scripts/provision-club.ts clubs/<slug>.json --url <SUPABASE_URL> --service-key <KEY> --temp-password <PW>
import { createClient } from "npm:@supabase/supabase-js@2.88.0";
import { parseArgs } from "jsr:@std/cli@1.0.32/parse-args";

export type ClubConfig = {
  club_name: string; slug: string; group_mode: "open" | "by_group"; edition: "free" | "pro"; primary_color?: string;
  groups: { name: string; sort_order: number; ages?: [number, number] }[];
  default_group: string;
  season?: { name: string; reference_year: number; change_date: string };
  first_admin: { email: string; full_name: string };
  tests?: { name: string; segment: string; unit: string; better: "lower" | "higher"; description?: string }[];
  alavanca_formula?: "esquelico" | "perna_altura" | "manual";
};
const SEGMENTS = ["natacao", "ciclismo", "corrida", "transicoes", "outro"];
const UNITS = ["time", "distance", "reps", "points", "cm", "percent"];

export function validate(c: any): string[] {
  const e: string[] = [];
  const str = (v: unknown) => typeof v === "string" && v.trim() !== "";
  if (!str(c?.club_name)) e.push("club_name em falta");
  if (!/^[a-z0-9-]+$/.test(c?.slug ?? "")) e.push("slug inválido (a-z, 0-9, -)");
  if (!["open", "by_group"].includes(c?.group_mode)) e.push("group_mode inválido (open | by_group)");
  if (!["free", "pro"].includes(c?.edition)) e.push("edition inválida (free | pro)");
  if (c?.primary_color !== undefined && !/^#[0-9a-fA-F]{6}$/.test(c.primary_color)) e.push("primary_color inválida (#rrggbb)");
  if (!Array.isArray(c?.groups) || c.groups.length === 0) e.push("groups em falta");
  else {
    const names = c.groups.map((g: any) => g?.name);
    if (!names.every(str)) e.push("grupo sem nome");
    if (new Set(names).size !== names.length) e.push("nomes de grupo repetidos");
    for (const g of c.groups) {
      if (g.ages !== undefined && !(Array.isArray(g.ages) && g.ages.length === 2 && g.ages.every(Number.isInteger) && g.ages[0] <= g.ages[1])) {
        e.push(`ages inválido em ${g.name}`);
      }
    }
    const rs = c.groups.filter((g: any) => Array.isArray(g.ages)).map((g: any) => g.ages).sort((a: number[], b: number[]) => a[0] - b[0]);
    for (let i = 1; i < rs.length; i++) if (rs[i][0] <= rs[i - 1][1]) e.push("faixas etárias sobrepostas");
    if (!names.includes(c.default_group)) e.push("default_group não é um dos grupos");
  }
  if (c?.season !== undefined) {
    const s = c.season;
    if (!str(s.name) || !Number.isInteger(s.reference_year) || !/^\d{4}-\d{2}-\d{2}$/.test(s.change_date ?? "")) e.push("season inválida");
  }
  if (!/^[^@\s]+@[^@\s]+$/.test(c?.first_admin?.email ?? "")) e.push("first_admin.email inválido");
  if (c?.alavanca_formula !== undefined && !["esquelico", "perna_altura", "manual"].includes(c.alavanca_formula)) e.push("alavanca_formula inválida");
  for (const t of c?.tests ?? []) {
    if (typeof t?.name !== "string" || !t.name.trim()) e.push("teste sem nome");
    else if (!SEGMENTS.includes(t.segment) || !UNITS.includes(t.unit) || !["lower", "higher"].includes(t.better)) e.push(`teste inválido: ${t.name}`);
  }
  return e;
}

export async function provision(c: ClubConfig, url: string, serviceKey: string, tempPassword: string) {
  const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const ok = <T>(r: { data: T; error: any }, what: string): T => {
    if (r.error) throw new Error(`${what}: ${r.error.message}`);
    return r.data;
  };
  const summary: Record<string, unknown> = { groups_created: 0, groups_updated: 0, rules_set: 0 };

  // groups (by name)
  const existing = ok(await db.from("groups").select("id, name, sort_order"), "groups") as any[];
  const ids = new Map(existing.map((g) => [g.name, g.id]));
  for (const g of c.groups) {
    const cur = existing.find((x) => x.name === g.name);
    if (!cur) {
      const ins = ok(await db.from("groups").insert({ name: g.name, sort_order: g.sort_order }).select("id").single(), "insert group") as any;
      ids.set(g.name, ins.id);
      (summary.groups_created as number)++;
    } else if (cur.sort_order !== g.sort_order) {
      ok(await db.from("groups").update({ sort_order: g.sort_order }).eq("id", cur.id), "update group");
      (summary.groups_updated as number)++;
    }
  }

  // club settings (single row)
  ok(await db.from("club_settings").upsert({
    id: true, club_name: c.club_name, group_mode: c.group_mode, edition: c.edition,
    primary_color: c.primary_color ?? null, default_group_id: ids.get(c.default_group),
    ...(c.alavanca_formula ? { alavanca_formula: c.alavanca_formula } : {}),
  }), "club_settings");

  // club tests: create missing ones by name; existing tests (and their results) are never changed
  summary.tests_created = 0;
  if (c.tests?.length) {
    const have = new Set((ok(await db.from("tests").select("name"), "tests") as any[]).map((t) => t.name.toLowerCase()));
    const missing = c.tests.filter((t) => !have.has(t.name.toLowerCase()));
    if (missing.length) ok(await db.from("tests").insert(missing), "insert tests");
    summary.tests_created = missing.length;
  }

  // age rules: only rewrite when different
  const rules = ok(await db.from("group_age_rules").select("group_id, ages"), "rules") as any[];
  for (const g of c.groups.filter((g) => g.ages)) {
    const want = `[${g.ages![0]},${g.ages![1] + 1})`;
    const gid = ids.get(g.name);
    if (rules.find((r) => r.group_id === gid)?.ages === want) continue;
    ok(await db.from("group_age_rules").upsert({ group_id: gid, ages: want }), `age rule ${g.name}`);
    (summary.rules_set as number)++;
  }

  if (c.season) {
    ok(await db.from("seasons").upsert(c.season, { onConflict: "name" }), "season");
  }

  // first admin
  const { data: prof } = await db.from("profiles").select("id").eq("email", c.first_admin.email).maybeSingle();
  if (prof) summary.admin = "já existe";
  else {
    const u = await db.auth.admin.createUser({
      email: c.first_admin.email, password: tempPassword, email_confirm: true,
      app_metadata: { role: "admin" }, user_metadata: { full_name: c.first_admin.full_name },
    });
    if (u.error) throw new Error(`admin: ${u.error.message}`);
    ok(await db.from("profiles").update({ role: "admin", must_change_password: true, full_name: c.first_admin.full_name }).eq("id", u.data.user!.id), "admin profile");
    summary.admin = "criado";
  }
  await db.rpc("log_event", { p_action: "club_provisioned", p_details: { slug: c.slug, ...summary } });
  return summary;
}

if (import.meta.main) {
  const a = parseArgs(Deno.args, { string: ["url", "service-key", "temp-password"] });
  const file = String(a._[0] ?? "");
  const fail = (m: string) => { console.error(`Erro: ${m}`); Deno.exit(1); };
  if (!file || !a.url || !a["service-key"]) fail("uso: provision-club.ts <config.json> --url URL --service-key KEY --temp-password PW");
  let cfg: any;
  try { cfg = JSON.parse(await Deno.readTextFile(file)); } catch (e) { fail(`config ilegível: ${(e as Error).message}`); }
  const errs = validate(cfg);
  if (errs.length) fail(errs.join("; "));
  const pw = a["temp-password"] ?? "";
  if (pw.length < 10) fail("--temp-password: mínimo 10 caracteres");
  try {
    console.log(JSON.stringify({ club: cfg.club_name, ...(await provision(cfg, a.url!, a["service-key"]!, pw)) }, null, 2));
  } catch (e) { fail((e as Error).message); }
}
