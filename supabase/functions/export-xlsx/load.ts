// Gathers every club table into sheet specs. Uses whatever client it is given, so RLS still applies in user mode.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2.88.0";
import type { ColType, ExportData, SheetSpec } from "../_shared/workbook.ts";

type Row = Record<string, any>;
export type Scope = "all" | "own" | "template";

async function all(c: SupabaseClient, table: string, select = "*"): Promise<Row[]> {
  const out: Row[] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await c.from(table).select(select).range(from, from + 999);
    if (error) throw new Error(`${table}: ${error.message}`);
    out.push(...(data as Row[]));
    if (!data || data.length < 1000) return out;
  }
}

const typeOf = (t: string): ColType => (t === "date" ? "date" : t === "bool" ? "bool" : t === "int" || t === "num" ? "number" : "text");

async function importCols(c: SupabaseClient, kind: string) {
  const { data, error } = await c.rpc("import_columns", { p_kind: kind });
  if (error) throw new Error(`import_columns(${kind}): ${error.message}`);
  return (data as Row[]).sort((a, b) => a.sort - b.sort).map((r) => ({ key: r.key, header: r.header_pt, type: typeOf(r.type) }));
}

export function fmtSeconds(s: number | null | undefined): string | null {
  if (s === null || s === undefined) return null;
  const neg = s < 0 ? "-" : "";
  let r = Math.abs(Number(s));
  const h = Math.floor(r / 3600); r -= h * 3600;
  const m = Math.floor(r / 60); r -= m * 60;
  const sec = (Math.round(r * 10) / 10).toString().replace(".", ",");
  const ss = r < 10 ? `0${sec}` : sec;
  return h ? `${neg}${h}:${String(m).padStart(2, "0")}:${ss}` : `${neg}${m}:${ss}`;
}

const ATT: Record<string, string> = { present: "Presente", absent: "Falta", excused: "Justificada", race: "Prova" };
export function attendanceLabel(status: string): string {
  return ATT[status] ?? status;
}

const SEG: Record<string, string> = { natacao: "Natação", ciclismo: "Ciclismo", corrida: "Corrida", transicoes: "Transições", outro: "Outro" };
const ageRange = (r: string | null) => {
  const m = r?.match(/^\[(\d+),(\d+)\)$/);
  return m ? `${m[1]}–${Number(m[2]) - 1}` : r ?? null;
};
const cols = (...c: [string, string, ColType?][]) => c.map(([key, header, type]) => ({ key, header, type: type ?? "text" }));

export async function loadExportData(c: SupabaseClient, scope: Scope, ownGroupIds: string[], exportedBy: string): Promise<ExportData> {
  const info = { exportedAt: new Date(), exportedBy, scope };
  const athleteCols = await importCols(c, "athletes");
  if (scope === "template") return { sheets: [{ name: "Atletas", columns: athleteCols, rows: [] }], info };

  const [groups, rules, profiles, coachGroups, athletesAll, priv, med, exc] = await Promise.all([
    all(c, "groups"), all(c, "group_age_rules"), all(c, "profiles"), all(c, "coach_groups"),
    all(c, "athletes"), all(c, "athlete_private"), all(c, "athlete_medical"), all(c, "group_exceptions"),
  ]);
  const own = new Set(ownGroupIds);
  const athletes = scope === "own" ? athletesAll.filter((a) => own.has(a.group_id)) : athletesAll;
  const byId = <T extends Row>(xs: T[], k = "id") => new Map(xs.map((x) => [x[k], x]));
  const A = byId(athletes), G = byId(groups), P = byId(profiles), PR = byId(priv, "athlete_id"), M = byId(med, "athlete_id");
  const inScope = (r: Row) => A.has(r.athlete_id);
  const name = (id: string | null) => (id ? P.get(id)?.full_name ?? P.get(id)?.email ?? null : null);
  const ref = (id: string) => {
    const a = A.get(id)!;
    return { ftp_licence: a.ftp_licence, first_name: a.first_name, last_name: a.last_name, date_of_birth: a.date_of_birth };
  };
  const activeExc = byId(exc.filter((e) => e.active), "athlete_id");

  const [attCols, raceCols, testResCols, assessCols, bodyCols, sessions, attendance, races, tests, testResults, assessments, body] = await Promise.all([
    importCols(c, "attendance"), importCols(c, "race_results"), importCols(c, "test_results"), importCols(c, "assessments"),
    importCols(c, "body_measurements"),
    all(c, "sessions"), all(c, "attendance"), all(c, "race_results"), all(c, "tests"), all(c, "test_results"), all(c, "assessments"),
    all(c, "v_body_measurements"),
  ]);
  const S = byId(sessions), T = byId(tests);

  const sheets: SheetSpec[] = [
    {
      name: "Atletas", columns: athleteCols,
      rows: athletes.map((a) => ({
        ...a, ...(PR.get(a.id) ?? {}), ...(M.get(a.id) ?? {}), id: a.id,
        group_name: G.get(a.group_id)?.name,
        exception_kind: activeExc.get(a.id)?.kind, exception_reason: activeExc.get(a.id)?.reason,
      })),
    },
    {
      name: "Grupos", columns: cols(["name", "Nome"], ["description", "Descrição"], ["active", "Ativo", "bool"], ["ages", "Faixa etária"], ["coaches", "Treinadores"]),
      rows: groups.sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0)).map((g) => ({
        ...g, ages: ageRange(rules.find((r) => r.group_id === g.id)?.ages ?? null),
        coaches: coachGroups.filter((x) => x.group_id === g.id).map((x) => name(x.coach_id)).join(", "),
      })),
    },
    {
      name: "Treinadores",
      columns: cols(["full_name", "Nome"], ["email", "Email"], ["role", "Perfil"], ["active", "Ativo", "bool"], ["groups", "Grupos"], ["biometric_mode", "Biometria"], ["app_version", "Versão da app"]),
      rows: profiles.map((p) => ({ ...p, groups: coachGroups.filter((x) => x.coach_id === p.id).map((x) => G.get(x.group_id)?.name).join(", ") })),
    },
    {
      name: "Exceções",
      columns: cols(["athlete", "Atleta"], ["kind", "Tipo"], ["target", "Grupo destino"], ["reason", "Motivo"], ["set_by", "Definida por"], ["set_at", "Data", "date"], ["active", "Ativa", "bool"]),
      rows: exc.filter(inScope).map((e) => ({
        ...e, athlete: `${A.get(e.athlete_id)!.first_name} ${A.get(e.athlete_id)!.last_name}`,
        target: G.get(e.target_group_id)?.name, set_by: name(e.set_by),
      })),
    },
    {
      name: "Presenças", columns: attCols,
      rows: attendance.filter(inScope).map((r) => {
        const s = S.get(r.session_id)!;
        return { ...ref(r.athlete_id), session_date: s.starts_at, group_name: G.get(s.group_id)?.name, segment: SEG[s.segment] ?? s.segment, status: attendanceLabel(r.status) };
      }),
    },
    {
      name: "Resultados", columns: raceCols,
      rows: races.filter(inScope).map((r) => ({
        ...ref(r.athlete_id), ...r,
        overall_time: fmtSeconds(r.overall_seconds), swim: fmtSeconds(r.swim_seconds), t1: fmtSeconds(r.t1_seconds),
        bike: fmtSeconds(r.bike_seconds), t2: fmtSeconds(r.t2_seconds), run: fmtSeconds(r.run_seconds),
      })),
    },
    {
      name: "Testes",
      columns: cols(["name", "Nome"], ["segment", "Segmento"], ["unit", "Unidade"], ["better", "Melhor"], ["description", "Descrição"], ["creator", "Criado por"], ["archived", "Arquivado", "bool"]),
      rows: tests.map((t) => ({ ...t, segment: SEG[t.segment] ?? t.segment, creator: name(t.created_by) })),
    },
    {
      name: "Resultados de testes", columns: testResCols,
      rows: testResults.filter(inScope).map((r) => {
        const t = T.get(r.test_id)!;
        return {
          ...ref(r.athlete_id), test_name: t.name, segment: SEG[t.segment] ?? t.segment, unit: t.unit, better: t.better,
          date: r.date, value: t.unit === "time" ? fmtSeconds(r.value) : String(r.value).replace(".", ","), notes: r.notes,
        };
      }),
    },
    {
      name: "Avaliações", columns: assessCols,
      rows: assessments.filter(inScope).map((r) => ({ ...ref(r.athlete_id), ...r, segment: SEG[r.segment] ?? r.segment })),
    },
    {
      // import columns first (re-importable), then the calculated indices (ignored on import)
      name: "Medições",
      columns: [...bodyCols, ...cols(["imc", "IMC", "number"], ["indice_cormico", "Índice córmico", "number"],
        ["indice_esquelico", "Índice esquélico", "number"], ["perna_altura", "Perna/Altura", "number"], ["alavanca", "Alavanca", "number"],
        ["imc_z", "IMC z-score (OMS)", "number"], ["imc_categoria", "Categoria IMC (OMS)"],
        ["maturity_offset", "Anos até/desde o PHV", "number"], ["age_at_phv", "Idade estimada no PHV", "number"])],
      rows: body.filter(inScope).map((r) => ({ ...ref(r.athlete_id), ...r, alavanca_manual: r.alavanca_manual })),
    },
  ];
  return { sheets, info };
}
