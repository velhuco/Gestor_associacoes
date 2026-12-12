import { assert, assertEquals } from "jsr:@std/assert@1.0.19";
import { anon, elevate, fn, newUser, service } from "../_shared/test_env.ts";

const svc = service();
const admin = await newUser("admin");
const adminAal1 = admin.token;
const adminAal2 = await elevate(admin.client);
const { data: g } = await svc.from("groups").select("id").limit(1).single();
const coachEmail = `novo-${crypto.randomUUID().slice(0, 8)}@test.local`;
const tempPw = "Temporaria-123";
let coachId = "";
const opts = { sanitizeOps: false, sanitizeResources: false };

Deno.test("aal2 admin creates a coach", opts, async () => {
  const r = await fn("admin-users", adminAal2, {
    action: "create", email: coachEmail, full_name: "Novo Treinador", role: "coach", temp_password: tempPw, group_ids: [g!.id],
  });
  assertEquals(r.status, 200, JSON.stringify(r.body));
  coachId = r.body.user_id;
  const { data: cg } = await svc.from("coach_groups").select("group_id").eq("coach_id", coachId);
  assertEquals(cg!.map((x) => x.group_id), [g!.id]);
  const { data: log } = await svc.from("audit_log").select("actor").eq("action", "user_created").contains("details", { user_id: coachId });
  assertEquals(log![0].actor, admin.id);
});

Deno.test("aal1 admin is refused", opts, async () => {
  const r = await fn("admin-users", adminAal1, { action: "enable", user_id: admin.id });
  assertEquals(r.status, 403);
});

Deno.test("new coach signs in and must change password", opts, async () => {
  const c = anon();
  const s = await c.auth.signInWithPassword({ email: coachEmail, password: tempPw });
  assert(!s.error, s.error?.message);
  const { data } = await c.from("profiles").select("must_change_password").eq("id", coachId).single();
  assertEquals(data!.must_change_password, true);
});

Deno.test("coach cannot call admin-users", opts, async () => {
  const c = anon();
  const s = await c.auth.signInWithPassword({ email: coachEmail, password: tempPw });
  const r = await fn("admin-users", s.data.session!.access_token, {
    action: "create", email: "x@test.local", role: "coach", temp_password: "0123456789", group_ids: [],
  });
  assertEquals(r.status, 403);
});

Deno.test("short temp password is rejected", opts, async () => {
  const r = await fn("admin-users", adminAal2, { action: "reset_password", user_id: coachId, temp_password: "123" });
  assertEquals(r.status, 400);
});

Deno.test("disabled coach cannot sign in or refresh", opts, async () => {
  const c = anon();
  const s = await c.auth.signInWithPassword({ email: coachEmail, password: tempPw });
  const refresh = s.data.session!.refresh_token;
  const r = await fn("admin-users", adminAal2, { action: "disable", user_id: coachId });
  assertEquals(r.status, 200, JSON.stringify(r.body));
  const again = await anon().auth.signInWithPassword({ email: coachEmail, password: tempPw });
  assert(again.error, "sign-in should fail");
  const rf = await anon().auth.refreshSession({ refresh_token: refresh });
  assert(rf.error, "refresh should fail");
  const { data } = await svc.from("profiles").select("active").eq("id", coachId).single();
  assertEquals(data!.active, false);
});

Deno.test("enable and reset_password restore access", opts, async () => {
  assertEquals((await fn("admin-users", adminAal2, { action: "enable", user_id: coachId })).status, 200);
  const r = await fn("admin-users", adminAal2, { action: "reset_password", user_id: coachId, temp_password: "Outra-pass-456" });
  assertEquals(r.status, 200);
  const s = await anon().auth.signInWithPassword({ email: coachEmail, password: "Outra-pass-456" });
  assert(!s.error, s.error?.message);
});
