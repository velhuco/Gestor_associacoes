// Browser-side calls to the import RPCs, with the admin's own session (RLS and is_admin() apply).
// Called from the browser rather than through a server action so a 2,000-row file is not capped by
// the server-action body limit. An expired session sends the admin to sign in and back to /importar.
import { createBrowserClient } from '@/lib/supabase/browser';
import type { ImportKind, PreviewRow } from './kinds';

export type CommitResult = { inserted: number; updated?: number; tests_created?: number; sessions_created?: number };

export const SIGN_IN_AGAIN = '/entrar?voltar=/importar';

function isSessionError(status: number, message: string): boolean {
  return status === 401 || /jwt|token|session/i.test(message);
}

async function call<T>(fn: string, args: Record<string, unknown>): Promise<T> {
  const sb = createBrowserClient();
  const { data: { session } } = await sb.auth.getSession();
  if (!session) {
    window.location.assign(SIGN_IN_AGAIN);
    throw new Error('A sessão expirou. A redirecionar para entrar de novo…');
  }
  const { data, error, status } = await sb.rpc(fn, args);
  if (error) {
    if (isSessionError(status, error.message)) {
      window.location.assign(SIGN_IN_AGAIN);
      throw new Error('A sessão expirou. A redirecionar para entrar de novo…');
    }
    throw new Error(error.message);
  }
  return data as T;
}

export function importPreview(kind: ImportKind, rows: Record<string, string>[], groupList: Record<string, string>[] | null) {
  return call<PreviewRow[]>('import_preview', { p_kind: kind, p_rows: rows, p_group_list: groupList });
}

export function importCommit(kind: ImportKind, rows: Record<string, string>[], groupList: Record<string, string>[] | null) {
  return call<CommitResult>('import_commit', { p_kind: kind, p_rows: rows, p_group_list: groupList });
}
