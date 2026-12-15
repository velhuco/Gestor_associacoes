import { redirect } from 'next/navigation';
import { homeFor, panelRole, type PanelRole } from './access';
import { createServerClient } from './supabase/server';

export type PanelContext = {
  userId: string;
  fullName: string;
  role: PanelRole;
  clubName: string;
  groupMode: 'open' | 'by_group';
  primaryColor: string;
};
/** Kept for the admin pages that read it. */
export type AdminContext = PanelContext;

const DEFAULT_COLOR = '#98c43b';

// The proxy already gates panel routes; this re-checks on the server and loads what every page shows.
// Admins and coaches both need the 2-step code and an active profile.
export async function getStaffContext(): Promise<PanelContext> {
  const sb = await createServerClient();
  const { data: { user } } = await sb.auth.getUser();
  if (!user) redirect('/entrar');
  const { data: aal } = await sb.auth.mfa.getAuthenticatorAssuranceLevel();
  if (aal?.currentLevel !== 'aal2') redirect('/entrar/totp');
  const [{ data: prof }, { data: club }] = await Promise.all([
    sb.from('profiles').select('full_name, email, role, active').eq('id', user.id).single(),
    sb.from('club_settings').select('club_name, group_mode, primary_color').single(),
  ]);
  const role = panelRole(prof?.role);
  if (!prof || !role || !prof.active) redirect('/sem-acesso');
  return {
    userId: user.id,
    fullName: prof.full_name ?? prof.email ?? '',
    role,
    clubName: club?.club_name ?? '',
    groupMode: club?.group_mode === 'open' ? 'open' : 'by_group',
    primaryColor: club?.primary_color ?? DEFAULT_COLOR,
  };
}

/** For admin-only pages and actions: a coach is sent back to their own start page. */
export async function getAdminContext(): Promise<PanelContext> {
  const ctx = await getStaffContext();
  if (ctx.role !== 'admin') redirect(homeFor(ctx.role));
  return ctx;
}
