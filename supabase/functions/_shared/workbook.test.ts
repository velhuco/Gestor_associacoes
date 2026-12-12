import { assert, assertEquals } from "jsr:@std/assert@1.0.19";
import ExcelJS from "npm:exceljs@4.4.0";
import { buildWorkbook } from "./workbook.ts";

Deno.test("buildWorkbook writes sheets, headers, dates and rows", async () => {
  const bytes = await buildWorkbook({
    sheets: [
      { name: "Atletas", columns: [{ key: "n", header: "Nome", type: "text" }, { key: "d", header: "Data de nascimento", type: "date" }],
        rows: [{ n: "Ana", d: "2015-03-05" }, { n: "Bruno", d: null }] },
      { name: "Grupos", columns: [{ key: "g", header: "Nome", type: "text" }, { key: "a", header: "Ativo", type: "bool" }], rows: [{ g: "G1", a: true }] },
    ],
    info: { exportedAt: new Date(), exportedBy: "teste", scope: "all" },
  });
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.load(bytes.buffer as ArrayBuffer);
  assertEquals(wb.worksheets.map((w) => w.name), ["Atletas", "Grupos", "Info"]);
  const ws = wb.getWorksheet("Atletas")!;
  assertEquals((ws.getRow(1).values as unknown[]).slice(1), ["Nome", "Data de nascimento"]);
  const d = ws.getCell("B2");
  assert(d.value instanceof Date);
  assertEquals((d.value as Date).toISOString().slice(0, 10), "2015-03-05");
  assertEquals(d.numFmt, "dd/mm/yyyy");
  assertEquals(ws.actualRowCount, 3);
  assertEquals(wb.getWorksheet("Grupos")!.getCell("B2").value, "Sim");
  assert(ws.getRow(1).font?.bold);
});
