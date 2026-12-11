import { redirect } from 'next/navigation';
import { createServerClient } from './supabase/server';

export type AdminContext = {
  userId: string;
  fullName: string;
  clubName: string;
  groupMode: 'open' | 'by_group';
  primaryColor: string;
};

const DEFAULT_COLOR = '#98c43b';

// The middleware already gates panel routes; this re-checks on the server and loads what every page shows.
export async function getAdminContext(): Promise<AdminContext> {
  const sb = await createServerClient();
  const { data: { user } } = await sb.auth.getUser();
  if (!user) redirect('/entrar');
  const { data: aal } = await sb.auth.mfa.getAuthenticatorAssuranceLevel();
  if (aal?.currentLevel !== 'aal2') redirect('/entrar/totp');
  const [{ data: prof }, { data: club }] = await Promise.all([
    sb.from('profiles').select('full_name, email, role, active').eq('id', user.id).single(),
    sb.from('club_settings').select('club_name, group_mode, primary_color').single(),
  ]);
  if (!prof || prof.role !== 'admin' || !prof.active) redirect('/sem-acesso');
  return {
    userId: user.id,
    fullName: prof.full_name ?? prof.email ?? '',
    clubName: club?.club_name ?? '',
    groupMode: club?.group_mode === 'open' ? 'open' : 'by_group',
    primaryColor: club?.primary_color ?? DEFAULT_COLOR,
  };
}
