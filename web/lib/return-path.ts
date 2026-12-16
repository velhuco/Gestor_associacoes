// Only same-site panel paths are accepted as a return target, never an absolute or protocol-relative URL.
export function safeReturnPath(p: string | null | undefined): string {
  if (!p || !p.startsWith('/')) return '/painel';
  // Read it the way the browser will: tabs and newlines vanish and \ counts as /, so '/\t/evil' is '//evil'.
  const base = 'https://painel.invalid';
  let u: URL;
  try { u = new URL(p, base); } catch { return '/painel'; }
  if (u.origin !== base || u.pathname.startsWith('/entrar')) return '/painel';
  return u.pathname + u.search + u.hash;
}

// The page to come back to after signing in: path plus its query (filters, selected group).
export function returnTarget(pathname: string, search: string): string {
  return search && search !== '?' ? pathname + search : pathname;
}
