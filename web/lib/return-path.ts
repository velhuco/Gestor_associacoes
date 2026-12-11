// Only same-site panel paths are accepted as a return target, never an absolute or protocol-relative URL.
export function safeReturnPath(p: string | null | undefined): string {
  if (!p || !p.startsWith('/') || p.startsWith('//') || p.startsWith('/\\') || p.startsWith('/entrar')) return '/painel';
  return p;
}
