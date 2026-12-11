import type { Metadata } from 'next';
import './globals.css';

export const metadata: Metadata = { title: 'Gestor de Atletas', robots: { index: false, follow: false } };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return <html lang="pt-PT"><body>{children}</body></html>;
}
