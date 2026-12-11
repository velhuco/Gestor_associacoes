import { Nav } from '@/components/Nav';
import { getAdminContext } from '@/lib/auth';

export default async function PanelLayout({ children }: { children: React.ReactNode }) {
  const ctx = await getAdminContext();
  return (
    <div className="web" style={{ ['--accent' as string]: ctx.primaryColor }}>
      <Nav clubName={ctx.clubName} />
      <main>{children}</main>
    </div>
  );
}
