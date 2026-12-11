// File → sheets of rows keyed by header, in the browser. .xlsx via read-excel-file, .csv via papaparse.
// Row numbers are the spreadsheet's own (header on row 1 → first data row is 2) so error messages point
// to the line the admin sees in Excel. Fully empty rows are skipped; their numbers are not reused.
import Papa from 'papaparse';
import readXlsxFile from 'read-excel-file/browser';

export type ParsedRow = { rowNo: number; cells: Record<string, string> };
export type ParsedSheet = { name: string; headers: string[]; rows: ParsedRow[] };
export type ParsedFile = { sheets: ParsedSheet[] };

type Cell = string | number | boolean | Date | null | undefined;

const colLetter = (i: number): string => (i >= 26 ? colLetter(Math.floor(i / 26) - 1) : '') + String.fromCharCode(65 + (i % 26));

// Dates come out as ISO (yyyy-mm-dd); text is passed through as typed ("05/03/2015" is parsed by the database).
export function cellText(v: Cell): string {
  if (v === null || v === undefined) return '';
  if (v instanceof Date) {
    if (Number.isNaN(v.getTime())) return '';
    // read-excel-file builds dates in UTC; the extra second absorbs float artefacts like 23:59:59.999.
    return new Date(v.getTime() + 1000).toISOString().slice(0, 10);
  }
  if (typeof v === 'number') return Number.isInteger(v) ? String(v) : String(Number(v.toPrecision(15)));
  if (typeof v === 'boolean') return v ? 'true' : 'false';
  return String(v).trim();
}

// A 2D grid (row index 0 = spreadsheet row 1) → headers + numbered rows.
export function sheetFromGrid(name: string, grid: Cell[][]): ParsedSheet {
  const text = grid.map((r) => (r ?? []).map(cellText));
  const headerIdx = text.findIndex((r) => r.some((c) => c !== ''));
  if (headerIdx < 0) return { name, headers: [], rows: [] };
  const width = Math.max(0, ...text.map((r) => r.length));
  const body = text.slice(headerIdx + 1);
  const raw = text[headerIdx];

  // Columns with neither a header nor any data are dropped; a blank (or merged) header cell over data is
  // named after its column letter; repeated headers get " (2)", " (3)"…
  const cols: { idx: number; header: string }[] = [];
  const seen = new Map<string, number>();
  for (let i = 0; i < width; i++) {
    let h = (raw[i] ?? '').replace(/\s+/g, ' ').trim();
    if (!h) {
      if (!body.some((r) => (r[i] ?? '') !== '')) continue;
      h = `Coluna ${colLetter(i)}`;
    }
    const n = (seen.get(h.toLowerCase()) ?? 0) + 1;
    seen.set(h.toLowerCase(), n);
    cols.push({ idx: i, header: n > 1 ? `${h} (${n})` : h });
  }

  const rows: ParsedRow[] = [];
  body.forEach((r, j) => {
    if (!r.some((c) => c !== '')) return;
    const cells: Record<string, string> = {};
    for (const c of cols) cells[c.header] = r[c.idx] ?? '';
    rows.push({ rowNo: headerIdx + 2 + j, cells });
  });
  return { name, headers: cols.map((c) => c.header), rows };
}

// UTF-8 when valid (with or without BOM), otherwise Windows-1252 — what Excel in Portuguese saves as "CSV".
export function decodeText(buf: ArrayBuffer): string {
  try {
    return new TextDecoder('utf-8', { fatal: true }).decode(buf).replace(/^﻿/, '');
  } catch {
    return new TextDecoder('windows-1252').decode(buf);
  }
}

function parseCsv(text: string, name: string): ParsedSheet {
  const res = Papa.parse<string[]>(text, { delimiter: '', skipEmptyLines: false }); // '' = detect , ; or tab
  const grid = res.data;
  if (grid.length && grid[grid.length - 1].every((c) => c === '')) grid.pop(); // trailing newline
  return sheetFromGrid(name, grid);
}

export async function parseFile(file: File): Promise<ParsedFile> {
  const ext = file.name.toLowerCase().split('.').pop();
  if (ext === 'csv' || ext === 'txt') {
    return { sheets: [parseCsv(decodeText(await file.arrayBuffer()), file.name.replace(/\.[^.]+$/, ''))] };
  }
  if (ext === 'xlsx') {
    let sheets;
    try {
      sheets = await readXlsxFile(file);
    } catch {
      throw new Error('Não foi possível ler o ficheiro Excel. Guarde-o como .xlsx e tente de novo.');
    }
    return { sheets: sheets.map((s) => sheetFromGrid(s.sheet, s.data as Cell[][])) };
  }
  throw new Error('Formato não suportado: use um ficheiro .xlsx ou .csv.');
}
