'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useState } from 'react';
import { navFor, type PanelRole } from '@/lib/access';
import { SignOutButton } from './SignOutButton';

// Order follows docs/wireframes/web (sidebar); a coach sees only the pages they can open.
export function Nav({ clubName, role }: { clubName: string; role: PanelRole }) {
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
        {navFor(role).map((n) => (
          <Link key={n.href} href={n.href} onClick={() => setOpen(false)}
            aria-current={path === n.href || path.startsWith(n.href + '/') ? 'page' : undefined}>{n.label}</Link>
        ))}
        <SignOutButton />
      </div>
    </nav>
  );
}
