// What can be imported, and helpers shared by the wizard steps (pure, unit-tested).
import type { ImportColumn } from './map';

export const KINDS = [
  { kind: 'athletes', label: 'Atletas e sócios', short: 'Atletas' },
  { kind: 'attendance', label: 'Assiduidade (histórico)', short: 'Assiduidade' },
  { kind: 'race_results', label: 'Resultados de provas', short: 'Provas' },
  { kind: 'test_results', label: 'Resultados de testes', short: 'Testes' },
  { kind: 'assessments', label: 'Avaliações', short: 'Avaliações' },
  { kind: 'body_measurements', label: 'Dados biométricos', short: 'Dados biométricos' },
] as const;

export type ImportKind = (typeof KINDS)[number]['kind'];

export function kindLabel(kind: string): string {
  return KINDS.find((k) => k.kind === kind)?.short ?? kind;
}

export type PreviewStatus = 'novo' | 'atualizar' | 'erro';
export type PreviewRow = { row_no: number; status: PreviewStatus; athlete_id: string | null; group_id: string | null; messages: string[] | null };

// The database numbers rows 1..n in the order sent; the admin knows them by spreadsheet line.
// Translates both the row number and "(linha n)" inside messages.
export function toSheetLines(preview: PreviewRow[], rowNos: number[]): (PreviewRow & { line: number })[] {
  const line = (i: number) => rowNos[i - 1] ?? i;
  return preview.map((p) => ({
    ...p,
    line: line(p.row_no),
    messages: p.messages?.map((m) => m.replace(/\(linha (\d+)\)/g, (_, n) => `(linha ${line(Number(n))})`)) ?? null,
  }));
}

export function countByStatus(preview: { status: PreviewStatus }[]): Record<PreviewStatus, number> {
  const c = { novo: 0, atualizar: 0, erro: 0 };
  for (const p of preview) c[p.status]++;
  return c;
}

const csvCell = (s: string) => (/[;"\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s);

// Semicolon-separated with a BOM: opens with accents intact in Excel set to Portuguese.
export function toCsv(rows: string[][]): string {
  return '﻿' + rows.map((r) => r.map(csvCell).join(';')).join('\r\n') + '\r\n';
}

export function templateCsv(columns: ImportColumn[]): string {
  return toCsv([[...columns].sort((a, b) => a.sort - b.sort).map((c) => c.header_pt)]);
}

export function errorReportCsv(rows: { line: number; status: PreviewStatus; messages: string[] | null }[]): string {
  return toCsv([['Linha', 'Erro'], ...rows.filter((r) => r.status === 'erro').map((r) => [String(r.line), (r.messages ?? []).join(' · ')])]);
}

// "Nome completo" in the athlete → group list: first word is the first name, the rest the surname (as the database does).
export function splitFullName(row: Record<string, string>): Record<string, string> {
  if (row.first_name || !row.full_name) return row;
  const v = row.full_name.trim().replace(/\s+/g, ' ');
  const i = v.indexOf(' ');
  if (i < 0) return row;
  return { ...row, first_name: v.slice(0, i), last_name: v.slice(i + 1) };
}
