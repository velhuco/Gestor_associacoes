import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1.0.19";
import { createClient } from "npm:@supabase/supabase-js@2.88.0";
import { validate } from "./provision-club.ts";

const URL = Deno.env.get("API_URL") ?? "http://127.0.0.1:54321";
const KEY = Deno.env.get("SERVICE_ROLE_KEY")!;
const ANON = Deno.env.get("ANON_KEY")!;
const PW = "Provisorio-2026";
const db = createClient(URL, KEY, { auth: { persistSession: false } });
const opts = { sanitizeOps: false, sanitizeResources: false };
const cfgPath = new globalThis.URL("../clubs/triatlo-viseu.json", import.meta.url).pathname;
const script = new globalThis.URL("./provision-club.ts", import.meta.url).pathname;
const run = (cfg: string) =>
  new Deno.Command(Deno.execPath(), { args: ["run", "-A", script, cfg, "--url", URL, "--service-key", KEY, "--temp-password", PW] }).output();
const names = ["Iniciação 1", "Iniciação 2", "Formação", "Formação Avançada"];
async function counts() {
  const { data: g } = await db.from("groups").select("id, name").in("name", names);
  const { count: r } = await db.from("group_age_rules").select("*", { count: "exact", head: true });
  const { count: s } = await db.from("seasons").select("*", { count: "exact", head: true }).eq("name", "2027");
  const { count: a } = await db.from("profiles").select("*", { count: "exact", head: true }).eq("email", "admin@triatlo-viseu.invalid");
  const { count: t } = await db.from("tests").select("*", { count: "exact", head: true }).in("name", ["Natação 50m", "Corrida 3000m", "CMJ", "SJ", "Assimetria MI"]);
  return { groups: g!.length, rules: r, seasons: s, admins: a, tests: t };
}

Deno.test("provisions Triatlo Viseu and the first admin", opts, async () => {
  const out = await run(cfgPath);
  assertEquals(out.code, 0, new TextDecoder().decode(out.stderr));
  const { data: cs } = await db.from("club_settings").select("club_name, group_mode, primary_color, default_group_id").single();
  assertEquals([cs!.club_name, cs!.group_mode, cs!.primary_color], ["Triatlo Viseu", "open", "#98c43b"]);
  const c = await counts();
  assertEquals(c, { groups: 4, rules: 4, seasons: 1, admins: 1, tests: 5 });
  const anon = createClient(URL, ANON, { auth: { persistSession: false } });
  const s = await anon.auth.signInWithPassword({ email: "admin@triatlo-viseu.invalid", password: PW });
  assert(!s.error, s.error?.message);
  const { data: p } = await anon.from("profiles").select("role, must_change_password").eq("email", "admin@triatlo-viseu.invalid").single();
  assertEquals(p, { role: "admin", must_change_password: true });
});

Deno.test("second run is a no-op", opts, async () => {
  const before = await counts();
  const out = await run(cfgPath);
  assertEquals(out.code, 0);
  const summary = JSON.parse(new TextDecoder().decode(out.stdout));
  assertEquals([summary.groups_created, summary.rules_set, summary.admin, summary.tests_created], [0, 0, "já existe", 0]);
  assertEquals(await counts(), before);
});

Deno.test("invalid group_mode exits non-zero and writes nothing", opts, async () => {
  const bad = JSON.parse(await Deno.readTextFile(cfgPath));
  bad.group_mode = "mixed";
  bad.club_name = "Não deve gravar";
  const f = await Deno.makeTempFile({ suffix: ".json" });
  await Deno.writeTextFile(f, JSON.stringify(bad));
  const out = await run(f);
  assertEquals(out.code, 1);
  assertStringIncludes(new TextDecoder().decode(out.stderr), "group_mode inválido");
  const { data: cs } = await db.from("club_settings").select("club_name").single();
  assertEquals(cs!.club_name, "Triatlo Viseu");
});

Deno.test("validate catches overlapping ages and unknown default group", () => {
  const e = validate({
    club_name: "X", slug: "x", group_mode: "open", edition: "free", default_group: "Z",
    groups: [{ name: "A", sort_order: 1, ages: [6, 8] }, { name: "B", sort_order: 2, ages: [8, 9] }],
    first_admin: { email: "a@b" },
  });
  assert(e.includes("faixas etárias sobrepostas"));
  assert(e.includes("default_group não é um dos grupos"));
});
