// Who may open which part of the panel. Admins open everything; coaches open an allow-list (the athletes and
// the training schedule). The proxy, the panel layout and the admin pages all check this; the database's
// RLS still decides what each person can read and change.
export type PanelRole = 'admin' | 'coach';

export const NAV: { href: string; label: string; coach?: true }[] = [
  { href: '/painel', label: 'Painel' },
  { href: '/atletas', label: 'Atletas', coach: true },
  { href: '/horario', label: 'Horário dos treinos', coach: true },
  { href: '/treinadores', label: 'Treinadores e grupos' },
  { href: '/importar', label: 'Importar' },
  { href: '/exportar', label: 'Exportar e cópias' },
  { href: '/registo', label: 'Registo de alterações' },
  { href: '/mudancas-grupo', label: 'Mudanças de grupo' },
  { href: '/definicoes', label: 'Definições do clube' },
];

const COACH_ROOTS = NAV.filter((n) => n.coach).map((n) => n.href);
const COACH_DENIED = ['/atletas/novo'];

const under = (path: string, root: string) => path === root || path.startsWith(root + '/');

export function panelRole(role: unknown): PanelRole | null {
  return role === 'admin' || role === 'coach' ? role : null;
}

export function canOpen(role: PanelRole, path: string): boolean {
  if (role === 'admin') return true;
  if (COACH_DENIED.some((d) => under(path, d))) return false;
  return COACH_ROOTS.some((r) => under(path, r));
}

export const homeFor = (role: PanelRole) => (role === 'admin' ? '/painel' : '/atletas');

export const navFor = (role: PanelRole) => NAV.filter((n) => role === 'admin' || n.coach);
