import ExcelJS from "npm:exceljs@4.4.0";

export type ColType = "text" | "date" | "number" | "bool";
export type SheetSpec = {
  name: string;
  columns: { key: string; header: string; type: ColType }[];
  rows: Record<string, unknown>[];
};
export type ExportData = { sheets: SheetSpec[]; info: { exportedAt: Date; exportedBy: string; scope: string } };

function cell(v: unknown, t: ColType): unknown {
  if (v === null || v === undefined || v === "") return null;
  if (t === "date") return v instanceof Date ? v : new Date(`${String(v).slice(0, 10)}T00:00:00Z`);
  if (t === "number") return typeof v === "number" ? v : Number(v);
  if (t === "bool") return v === true || v === "true" ? "Sim" : "Não";
  return String(v);
}

export async function buildWorkbook(data: ExportData): Promise<Uint8Array> {
  const wb = new ExcelJS.Workbook();
  wb.created = data.info.exportedAt;
  for (const s of [...data.sheets, infoSheet(data)]) {
    const ws = wb.addWorksheet(s.name, { views: [{ state: "frozen", ySplit: 1 }] });
    ws.columns = s.columns.map((c) => ({
      header: c.header, key: c.key,
      width: Math.max(12, c.header.length + 2),
      style: c.type === "date" ? { numFmt: "dd/mm/yyyy" } : {},
    }));
    ws.getRow(1).font = { bold: true };
    for (const r of s.rows) {
      ws.addRow(Object.fromEntries(s.columns.map((c) => [c.key, cell(r[c.key], c.type)])));
    }
  }
  return new Uint8Array(await wb.xlsx.writeBuffer());
}

function infoSheet(d: ExportData): SheetSpec {
  return {
    name: "Info",
    columns: [{ key: "k", header: "Campo", type: "text" }, { key: "v", header: "Valor", type: "text" }],
    rows: [
      { k: "Exportado em", v: d.info.exportedAt.toISOString() },
      { k: "Exportado por", v: d.info.exportedBy },
      { k: "Âmbito", v: d.info.scope },
      ...d.sheets.map((s) => ({ k: `Linhas: ${s.name}`, v: String(s.rows.length) })),
    ],
  };
}
