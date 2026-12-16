import { Nav } from '@/components/Nav';
import { getStaffContext } from '@/lib/auth';

export default async function PanelLayout({ children }: { children: React.ReactNode }) {
  const ctx = await getStaffContext();
  return (
    <div className="web" style={{ ['--accent' as string]: ctx.primaryColor }}>
      <Nav clubName={ctx.clubName} role={ctx.role} />
      <main>{children}</main>
    </div>
  );
}
