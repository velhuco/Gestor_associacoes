'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useState } from 'react';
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
  // On a phone the links fold behind "Menu" (CSS hides them under 800px unless open).
  const [open, setOpen] = useState(false);
  useEffect(() => setOpen(false), [path]);
  return (
    <nav aria-label="Menu principal" className={open ? 'open' : undefined}>
      <div className="brandbar">
        <div className="brand">{clubName}<small>Gestor de Atletas</small></div>
        <button type="button" className="menubtn" aria-expanded={open} aria-controls="nav-links" onClick={() => setOpen((o) => !o)}>
          Menu
        </button>
      </div>
      <div className="links" id="nav-links">
        {NAV.map((n) => (
          <Link key={n.href} href={n.href} onClick={() => setOpen(false)}
            aria-current={path === n.href || path.startsWith(n.href + '/') ? 'page' : undefined}>{n.label}</Link>
        ))}
        <SignOutButton />
      </div>
    </nav>
  );
}
