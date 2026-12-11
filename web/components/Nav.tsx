'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { SignOutButton } from './SignOutButton';

// Order follows docs/wireframes/web (sidebar).
export const NAV: { href: string; label: string }[] = [
  { href: '/painel', label: 'Painel' },
  { href: '/atletas', label: 'Atletas' },
  { href: '/horario', label: 'Horário dos treinos' },
  { href: '/treinadores', label: 'Treinadores e grupos' },
  { href: '/importar', label: 'Importar' },
  { href: '/exportar', label: 'Exportar e cópias' },
  { href: '/registo', label: 'Registo de alterações' },
  { href: '/mudancas-grupo', label: 'Mudanças de grupo' },
  { href: '/definicoes', label: 'Definições do clube' },
];

export function Nav({ clubName }: { clubName: string }) {
  const path = usePathname();
  return (
    <nav aria-label="Menu principal">
      <div className="brand">{clubName}<small>Gestor de Atletas</small></div>
      {NAV.map((n) => (
        <Link key={n.href} href={n.href} aria-current={path === n.href || path.startsWith(n.href + '/') ? 'page' : undefined}>{n.label}</Link>
      ))}
      <SignOutButton />
    </nav>
  );
}
