import { assert, assertEquals } from "jsr:@std/assert@1.0.19";
import ExcelJS from "npm:exceljs@4.4.0";
import { ANON_KEY, API_URL, elevate, newUser, service } from "../_shared/test_env.ts";

const svc = service();
const tag = crypto.randomUUID().slice(0, 6);
const opts = { sanitizeOps: false, sanitizeResources: false };
const { data: groups } = await svc.from("groups").select("id").order("sort_order").limit(2);
const [g1, g2] = groups!.map((g) => g.id);
const admin = await newUser("admin");
const adminTok = await elevate(admin.client);
const c1 = await newUser("coach");
await svc.from("coach_groups").insert({ coach_id: c1.id, group_id: g1 });
const { data: ath } = await svc.from("athletes").insert([
  { first_name: "Ana", last_name: `Um-${tag}`, date_of_birth: "2015-03-05", group_id: g1 },
  { first_name: "Bruno", last_name: `Dois-${tag}`, date_of_birth: "2012-07-01", group_id: g2 },
]).select("id, last_name");
const [a1, a2] = ath!;
await svc.from("body_measurements").insert({ athlete_id: a1.id, date: "2026-12-01", weight_kg: 40, height_cm: 150, sitting_height_cm: 78 });
await svc.from("athlete_private").insert([{ athlete_id: a1.id, nif: "111" }, { athlete_id: a2.id, nif: "222" }]);
const { data: t } = await svc.from("tests").insert({ name: `100m-${tag}`, segment: "natacao", unit: "time", better: "lower" }).select("id").single();
await svc.from("test_results").insert([
  { test_id: t!.id, athlete_id: a1.id, date: "2026-10-01", value: 95.5 },
  { test_id: t!.id, athlete_id: a2.id, date: "2026-10-01", value: 80 },
]);
const setMode = (m: string) => svc.from("club_settings").update({ group_mode: m }).eq("id", true);

async function exportAs(token: string, scope: string) {
  const r = await fetch(`${API_URL}/functions/v1/export-xlsx`, {
    method: "POST", headers: { authorization: `Bearer ${token}`, apikey: ANON_KEY, "content-type": "application/json" },
    body: JSON.stringify({ scope }),
  });
  if (r.status !== 200) return { status: r.status, wb: null };
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.load(await r.arrayBuffer());
  return { status: 200, wb, type: r.headers.get("content-type"), disp: r.headers.get("content-disposition") };
}
function rows(wb: ExcelJS.Workbook, sheet: string): Record<string, unknown>[] {
  const ws = wb.getWorksheet(sheet)!;
  const head = (ws.getRow(1).values as string[]).slice(1);
  const out: Record<string, unknown>[] = [];
  ws.eachRow((r, i) => { if (i > 1) out.push(Object.fromEntries(head.map((h, j) => [h, r.getCell(j + 1).value]))); });
  return out;
}
const mine = (rs: Record<string, unknown>[]) => rs.filter((r) => String(r["Apelido"] ?? "").endsWith(tag));

Deno.test("admin exports all, with NIF and every sheet", opts, async () => {
  const r = await exportAs(adminTok, "all");
  assertEquals(r.status, 200);
  assert(r.disp!.includes("triatlo-viseu-all-"), r.disp!);
  assertEquals(r.wb!.worksheets.map((w) => w.name),
    ["Atletas", "Grupos", "Treinadores", "Exceções", "Presenças", "Resultados", "Testes", "Resultados de testes", "Avaliações", "Medições", "Info"]);
  const at = mine(rows(r.wb!, "Atletas"));
  assertEquals(at.length, 2);
  assertEquals(at.map((x) => x["NIF"]).sort(), ["111", "222"]);
  const tr = mine(rows(r.wb!, "Resultados de testes"));
  assertEquals(tr.find((x) => x["Nome"] === "Ana")!["Resultado"], "1:35,5");
});

Deno.test("coach 'own' export only has own group", opts, async () => {
  await setMode("by_group");
  const r = await exportAs(c1.token, "own");
  assertEquals(r.status, 200);
  assertEquals(mine(rows(r.wb!, "Atletas")).map((x) => x["Nome"]), ["Ana"]);
  assertEquals(mine(rows(r.wb!, "Resultados de testes")).map((x) => x["Nome"]), ["Ana"]);
});

Deno.test("coach 'all': 403 in by_group, 200 in open", opts, async () => {
  await setMode("by_group");
  assertEquals((await exportAs(c1.token, "all")).status, 403);
  await setMode("open");
  const r = await exportAs(c1.token, "all");
  assertEquals(r.status, 200);
  assertEquals(mine(rows(r.wb!, "Atletas")).length, 2);
});

Deno.test("template has import headers and no rows", opts, async () => {
  const r = await exportAs(c1.token, "template");
  assertEquals(r.status, 200);
  const { data: ic } = await svc.rpc("import_columns", { p_kind: "athletes" });
  const ws = r.wb!.getWorksheet("Atletas")!;
  assertEquals((ws.getRow(1).values as string[]).slice(1), ic!.sort((a: any, b: any) => a.sort - b.sort).map((x: any) => x.header_pt));
  assertEquals(ws.actualRowCount, 1);
});

Deno.test("no token → 401", opts, async () => {
  const r = await fetch(`${API_URL}/functions/v1/export-xlsx`, { method: "POST", headers: { apikey: ANON_KEY }, body: "{}" });
  await r.body?.cancel();
  assert(r.status === 401 || r.status === 400);
});

Deno.test("cron mode: wrong secret 401; right secret stores today's file and keeps 12", opts, async () => {
  const call = (secret: string) => fetch(`${API_URL}/functions/v1/export-xlsx`, {
    method: "POST", headers: { "x-cron-secret": secret, apikey: ANON_KEY, authorization: `Bearer ${ANON_KEY}` },
    body: JSON.stringify({ scope: "all" }),
  });
  const bad = await call("errado");
  await bad.body?.cancel();
  assertEquals(bad.status, 401);
  const st = svc.storage.from("exports");
  const { data: existing } = await st.list("weekly", { limit: 1000 });
  if (existing?.length) await st.remove(existing.map((f) => `weekly/${f.name}`));
  for (let i = 1; i <= 13; i++) {
    await st.upload(`weekly/2020-01-${String(i).padStart(2, "0")}.xlsx`, new Uint8Array([1]), { upsert: true });
  }
  const r = await call(Deno.env.get("CRON_SECRET") ?? "local-cron-secret");
  const body = await r.json();
  assertEquals(r.status, 200, JSON.stringify(body));
  const today = `weekly/${new Date().toISOString().slice(0, 10)}.xlsx`;
  assertEquals(body.path, today);
  const { data: after } = await st.list("weekly", { limit: 1000 });
  const names = after!.map((f) => f.name).sort();
  assertEquals(names.length, 12);
  assert(names.includes(today.slice(7)));
  assert(!names.includes("2020-01-02.xlsx"), "oldest removed");
});
