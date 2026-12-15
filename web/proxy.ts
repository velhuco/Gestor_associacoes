import { createServerClient } from '@supabase/ssr';
import { NextResponse, type NextRequest } from 'next/server';
import { canOpen, homeFor, panelRole } from '@/lib/access';
import { returnTarget } from '@/lib/return-path';

const PUBLIC = ['/entrar', '/sem-acesso'];

export async function proxy(req: NextRequest) {
  let res = NextResponse.next({ request: req });
  const sb = createServerClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!, {
    cookies: {
      getAll: () => req.cookies.getAll(),
      setAll: (list) => {
        list.forEach(({ name, value }) => req.cookies.set(name, value));
        res = NextResponse.next({ request: req });
        list.forEach(({ name, value, options }) => res.cookies.set(name, value, options));
      },
    },
  });
  const path = req.nextUrl.pathname;
  const { data: { user } } = await sb.auth.getUser(); // also refreshes the session cookie

  const go = (to: string, keepPath = true) => {
    const back = returnTarget(path, req.nextUrl.search);
    const url = req.nextUrl.clone();
    url.pathname = to;
    url.search = '';
    if (keepPath && path !== '/' && !path.startsWith('/entrar')) url.searchParams.set('voltar', back);
    const r = NextResponse.redirect(url);
    res.cookies.getAll().forEach((c) => r.cookies.set(c));
    return r;
  };

  if (path === '/entrar/totp') return user ? res : go('/entrar', false);
  if (PUBLIC.includes(path)) return res;

  if (!user) return go('/entrar');
  const role = panelRole(user.app_metadata?.role);
  if (!role) return go('/sem-acesso', false);
  const { data: aal } = await sb.auth.mfa.getAuthenticatorAssuranceLevel();
  if (aal?.currentLevel !== 'aal2') return go('/entrar/totp');
  if (path === '/' || !canOpen(role, path)) return go(homeFor(role), false);
  return res;
}

export const config = { matcher: ['/((?!_next/|favicon.ico).*)'] };
