// Athletes list filters. The club has a few hundred people at most, so filtering runs on the server in memory.
export type AthleteRow = {
  id: string;
  first_name: string;
  last_name: string;
  date_of_birth: string | null;
  group_id: string | null;
  status: 'active' | 'inactive' | 'injured';
  is_member: boolean;
  in_school: boolean;
  ftp_licence: string | null;
  membership_number: string | null;
  licence_expiry: string | null;
  medical_exam_expiry: string | null;
};

export type Tipo = '' | 'escola' | 'socios' | 'ambos';
export type Estado = '' | 'active' | 'injured' | 'inactive';
export type Filters = { q: string; grupo: string; tipo: Tipo; estado: Estado; alertas: boolean };

const TIPOS: Tipo[] = ['escola', 'socios', 'ambos'];
const ESTADOS: Estado[] = ['active', 'injured', 'inactive'];

/** Lower case without accents, so "joao" finds "João". */
export function fold(s: string): string {
  return s.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().trim();
}

type Params = Record<string, string | string[] | undefined>;
const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) ?? '';

export function parseFilters(p: Params): Filters {
  const tipo = one(p.tipo) as Tipo, estado = one(p.estado) as Estado;
  return {
    q: one(p.q).trim(),
    grupo: one(p.grupo),
    tipo: TIPOS.includes(tipo) ? tipo : '',
    estado: ESTADOS.includes(estado) ? estado : '',
    alertas: one(p.alertas) === '1',
  };
}

export function filterAthletes(rows: AthleteRow[], f: Filters, alertIds: Set<string>): AthleteRow[] {
  const words = fold(f.q).split(/\s+/).filter(Boolean);
  return rows.filter((a) => {
    if (words.length) {
      const hay = fold(`${a.first_name} ${a.last_name} ${a.ftp_licence ?? ''} ${a.membership_number ?? ''}`);
      if (!words.every((w) => hay.includes(w))) return false;
    }
    if (f.grupo === 'sem' ? a.group_id !== null : f.grupo && a.group_id !== f.grupo) return false;
    if (f.tipo === 'escola' && !a.in_school) return false;
    if (f.tipo === 'socios' && !a.is_member) return false;
    if (f.tipo === 'ambos' && !(a.is_member && a.in_school)) return false;
    if (f.estado && a.status !== f.estado) return false;
    if (f.alertas && !alertIds.has(a.id)) return false;
    return true;
  });
}
