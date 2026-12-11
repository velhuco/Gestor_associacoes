// Only same-site panel paths are accepted as a return target, never an absolute or protocol-relative URL.
export function safeReturnPath(p: string | null | undefined): string {
  if (!p || !p.startsWith('/') || p.startsWith('//') || p.startsWith('/\\') || p.startsWith('/entrar')) return '/painel';
  return p;
}

// The page to come back to after signing in: path plus its query (filters, selected group).
export function returnTarget(pathname: string, search: string): string {
  return search && search !== '?' ? pathname + search : pathname;
}
