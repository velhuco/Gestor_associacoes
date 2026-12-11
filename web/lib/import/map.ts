// Header → import column key. Matching ignores accents, case, spaces and punctuation, so "CTT_Concelho",
// "ctt concelho" and "CTT-CONCELHO" are the same header. A file header matches, in order:
// a column's Portuguese header (import_columns.header_pt), its key, then a known alias (import_header_aliases).

export type ImportColumn = {
  key: string;
  header_pt: string;
  required: boolean;
  type: string;
  target: string;
  sort: number;
};

export type HeaderAlias = { kind: string; key: string; alias: string };
export type MatchHow = 'exato' | 'sinónimo';
export type Match = { key: string | null; how: MatchHow | null };

export function normHeader(s: string): string {
  return s.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
}

// Rows of import_header_aliases() for one kind → { normalised alias: key }.
export function aliasMap(rows: HeaderAlias[], kind: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const r of rows) if (r.kind === kind) out[normHeader(r.alias)] = r.key;
  return out;
}

export function autoMapDetailed(headers: string[], columns: ImportColumn[], aliases: Record<string, string>): Record<string, Match> {
  const byHeader = new Map<string, string>();
  for (const c of columns) {
    byHeader.set(normHeader(c.key), c.key);
    byHeader.set(normHeader(c.header_pt), c.key); // the Portuguese header wins over a key spelled the same
  }
  const byAlias = new Map(Object.entries(aliases).map(([a, k]) => [normHeader(a), k]));
  const known = new Set(columns.map((c) => c.key));
  const used = new Set<string>();
  const out: Record<string, Match> = {};
  for (const h of headers) {
    const n = normHeader(h);
    const exact = byHeader.get(n);
    const alias = byAlias.get(n);
    if (exact && !used.has(exact)) {
      used.add(exact);
      out[h] = { key: exact, how: 'exato' };
    } else if (alias && known.has(alias) && !used.has(alias)) {
      used.add(alias);
      out[h] = { key: alias, how: 'sinónimo' };
    } else {
      out[h] = { key: null, how: null };
    }
  }
  return out;
}

export function autoMap(headers: string[], columns: ImportColumn[], aliases: Record<string, string>): Record<string, string | null> {
  const d = autoMapDetailed(headers, columns, aliases);
  return Object.fromEntries(headers.map((h) => [h, d[h].key]));
}

// Rows keyed by column key, as the import RPCs expect; blank values are left out (an update never blanks a field).
export function applyMapping(rows: { cells: Record<string, string> }[], mapping: Record<string, string | null>): Record<string, string>[] {
  const pairs = Object.entries(mapping).filter((e): e is [string, string] => !!e[1]);
  return rows.map((r) => {
    const o: Record<string, string> = {};
    for (const [h, k] of pairs) {
      const v = r.cells[h]?.trim();
      if (v) o[k] = v;
    }
    return o;
  });
}
