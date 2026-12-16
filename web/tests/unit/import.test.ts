import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { parseFile } from '../../lib/import/parse';
import { aliasMap, applyMapping, autoMap, autoMapDetailed, normHeader, type ImportColumn } from '../../lib/import/map';
import { countByStatus, errorReportCsv, splitFullName, templateCsv, toSheetLines } from '../../lib/import/kinds';
import { buildXlsx } from '../fixtures/xlsx';

const xlsxFile = (bytes: Uint8Array, name = 'lista.xlsx') => new File([bytes as BlobPart], name);
const fixture = (name: string) => new File([readFileSync(path.join(__dirname, '../fixtures', name))], name);

const col = (key: string, header_pt: string, sort: number): ImportColumn =>
  ({ key, header_pt, required: false, type: 'text', target: 'athletes', sort });
const COLUMNS: ImportColumn[] = [
  col('first_name', 'Nome', 1), col('last_name', 'Apelido', 2), col('date_of_birth', 'Data de nascimento', 3),
  col('phone', 'Contacto principal', 7), col('email', 'Email', 8), col('municipality', 'Concelho', 39),
  col('full_name', 'Nome completo', 35),
];
const ALIASES = aliasMap([
  { kind: 'athletes', key: 'full_name', alias: 'nome' },
  { kind: 'athletes', key: 'phone', alias: 'telemovel' },
  { kind: 'athletes', key: 'municipality', alias: 'ctt_concelho' },
  { kind: 'athletes', key: 'email', alias: 'e-mail' },
  { kind: 'attendance', key: 'status', alias: 'presenca' },
], 'athletes');

describe('parseFile (.xlsx)', () => {
  it('skips an empty row and keeps Excel row numbers (header = row 1)', async () => {
    const bytes = buildXlsx([{ name: 'Folha1', rows: [
      ['Nome', 'Apelido'], ['Ana', 'Exemplo'], null, ['Rui', 'Ficticio'],
    ] }]);
    const { sheets } = await parseFile(xlsxFile(bytes));
    expect(sheets[0].rows.map((r) => r.rowNo)).toEqual([2, 4]);
    expect(sheets[0].rows[1].cells).toEqual({ Nome: 'Rui', Apelido: 'Ficticio' });
  });

  it('skips rows whose cells are all blank text too', async () => {
    const bytes = buildXlsx([{ name: 'Folha1', rows: [['Nome'], ['Ana'], ['  '], ['Rui']] }]);
    const { sheets } = await parseFile(xlsxFile(bytes));
    expect(sheets[0].rows.map((r) => r.rowNo)).toEqual([2, 4]);
  });

  it('turns an Excel date cell into ISO and passes date text through unchanged', async () => {
    const bytes = buildXlsx([{ name: 'Folha1', rows: [
      ['Nome', 'Data de nascimento', 'Data texto', 'Telemóvel'],
      ['Ana', new Date(Date.UTC(2015, 2, 5)), '05/03/2015', 912000001],
    ] }]);
    const { sheets } = await parseFile(xlsxFile(bytes));
    expect(sheets[0].rows[0].cells).toEqual({
      Nome: 'Ana', 'Data de nascimento': '2015-03-05', 'Data texto': '05/03/2015', 'Telemóvel': '912000001',
    });
  });

  it('trims headers, names blank or merged header cells that have data and drops empty columns', async () => {
    const bytes = buildXlsx([{ name: 'Folha1', rows: [
      ['  Nome ', 'Contacto', { merged: true }, null, 'Nome'],
      ['Ana', '912000001', '232000001', null, 'Outra'],
    ] }]);
    const { sheets } = await parseFile(xlsxFile(bytes));
    expect(sheets[0].headers).toEqual(['Nome', 'Contacto', 'Coluna C', 'Nome (2)']);
    expect(sheets[0].rows[0].cells).toEqual({ Nome: 'Ana', Contacto: '912000001', 'Coluna C': '232000001', 'Nome (2)': 'Outra' });
  });

  it('returns every sheet, and a header that starts below row 1 keeps Excel numbering', async () => {
    const bytes = buildXlsx([
      { name: 'Folha1', rows: [['Nome'], ['Ana']] },
      { name: 'Folha2', rows: [null, ['Nome'], ['Rui']] },
    ]);
    const { sheets } = await parseFile(xlsxFile(bytes));
    expect(sheets.map((s) => s.name)).toEqual(['Folha1', 'Folha2']);
    expect(sheets[1].rows).toEqual([{ rowNo: 3, cells: { Nome: 'Rui' } }]);
  });
});

describe('parseFile (.csv)', () => {
  it('reads a semicolon CSV with an empty row 3, keeping line numbers', async () => {
    const { sheets } = await parseFile(fixture('atletas-exemplo.csv'));
    expect(sheets).toHaveLength(1);
    expect(sheets[0].headers).toEqual(['Nome', 'Apelido', 'Data de nascimento', 'Telemóvel']);
    expect(sheets[0].rows.map((r) => r.rowNo)).toEqual([2, 4]);
    expect(sheets[0].rows[1].cells['Data de nascimento']).toBe('05/03/2015');
    expect(sheets[0].rows[0].cells.Nome).toBe('Inês');
  });

  it('decodes a Windows-1252 file (Excel "CSV (separado por vírgulas)")', async () => {
    const bytes = Uint8Array.from([...'Nome;Concelho\r\nJo'].map((c) => c.charCodeAt(0))
      .concat([0xe3, 0x6f, 0x3b, 0x56, 0x69, 0x73, 0x65, 0x75])); // "João;Viseu" with ã = 0xE3
    const { sheets } = await parseFile(new File([bytes], 'x.csv'));
    expect(sheets[0].rows[0].cells).toEqual({ Nome: 'João', Concelho: 'Viseu' });
  });

  it('parses a 2,000-row CSV in under 2 s', async () => {
    const lines = ['Nome;Apelido;Data de nascimento;Telemóvel;Morada;Notas'];
    for (let i = 0; i < 2000; i++) lines.push(`Atleta${i};Ficção Ãéíóú${i};05/03/2015;9120${String(i).padStart(5, '0')};Rua Exemplo, ${i};"nota; com separador"`);
    const file = new File([lines.join('\r\n')], 'grande.csv');
    const t0 = performance.now();
    const { sheets } = await parseFile(file);
    expect(performance.now() - t0).toBeLessThan(2000);
    expect(sheets[0].rows).toHaveLength(2000);
    expect(sheets[0].rows[1999]).toEqual({ rowNo: 2001, cells: {
      Nome: 'Atleta1999', Apelido: 'Ficção Ãéíóú1999', 'Data de nascimento': '05/03/2015', 'Telemóvel': '912001999',
      Morada: 'Rua Exemplo, 1999', Notas: 'nota; com separador',
    } });
  });

  it('refuses other file types with a Portuguese message', async () => {
    await expect(parseFile(new File(['x'], 'lista.pdf'))).rejects.toThrow('Formato não suportado');
  });
});

describe('autoMap', () => {
  it('maps by alias and by header, ignoring accents and case', () => {
    expect(autoMap(['Telemóvel', 'CTT_Concelho', 'Nome'], COLUMNS, ALIASES)).toEqual({
      'Telemóvel': 'phone', 'CTT_Concelho': 'municipality', Nome: 'first_name',
    });
  });

  it('matches headers regardless of accents, case, spaces and separators; unknown headers stay null', () => {
    expect(autoMap(['DATA DE NASCIMENTO', ' apelido ', 'E-Mail', 'Obs. internas'], COLUMNS, ALIASES)).toEqual({
      'DATA DE NASCIMENTO': 'date_of_birth', ' apelido ': 'last_name', 'E-Mail': 'email', 'Obs. internas': null,
    });
  });

  it('uses each field once and says how it matched', () => {
    expect(autoMapDetailed(['Nome', 'NOME', 'Telemovel'], COLUMNS, ALIASES)).toEqual({
      Nome: { key: 'first_name', how: 'exato' },
      NOME: { key: 'full_name', how: 'sinónimo' },
      Telemovel: { key: 'phone', how: 'sinónimo' },
    });
  });

  it('normalises like the database aliases', () => {
    expect(normHeader('  Código_Postal ')).toBe('codigo postal');
    expect(normHeader('N.º  Sócio')).toBe('n socio');
  });
});

describe('wizard helpers', () => {
  it('maps database row numbers and "(linha n)" back to spreadsheet lines', () => {
    const out = toSheetLines([
      { row_no: 1, status: 'novo', athlete_id: null, group_id: null, messages: null },
      { row_no: 2, status: 'erro', athlete_id: null, group_id: null, messages: ['Duplicado no ficheiro (linha 1)'] },
    ], [2, 7]);
    expect(out.map((r) => r.line)).toEqual([2, 7]);
    expect(out[1].messages).toEqual(['Duplicado no ficheiro (linha 2)']);
  });

  it('counts statuses and writes CSV that Excel reads', () => {
    expect(countByStatus([{ status: 'novo' }, { status: 'erro' }, { status: 'novo' }])).toEqual({ novo: 2, atualizar: 0, erro: 1 });
    expect(errorReportCsv([{ line: 4, status: 'erro', messages: ['Data inválida: 31/02/2014', 'x;y'] }, { line: 5, status: 'novo', messages: null }]))
      .toBe('﻿Linha;Erro\r\n4;"Data inválida: 31/02/2014 · x;y"\r\n');
    expect(templateCsv([col('last_name', 'Apelido', 2), col('first_name', 'Nome', 1)])).toBe('﻿Nome;Apelido\r\n');
  });

  it('applies the mapping, leaving blank cells and ignored columns out', () => {
    expect(applyMapping([{ cells: { NOME: 'Ana Exemplo', Lic: ' ', Obs: 'x' } }], { NOME: 'full_name', Lic: 'ftp_licence', Obs: null }))
      .toEqual([{ full_name: 'Ana Exemplo' }]);
    expect(splitFullName({ full_name: ' Ana  Maria Exemplo ' })).toEqual({ full_name: ' Ana  Maria Exemplo ', first_name: 'Ana', last_name: 'Maria Exemplo' });
  });
});
