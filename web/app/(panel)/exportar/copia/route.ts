import { NextResponse, type NextRequest } from 'next/server';
import { createServerClient } from '@/lib/supabase/server';

// Fresh 60-second signed URL for one weekly dump, created at click time so the page can stay open.
export async function GET(req: NextRequest) {
  const name = req.nextUrl.searchParams.get('nome') ?? '';
  if (!/^[\w.-]+\.xlsx$/.test(name)) return NextResponse.json({ error: 'Ficheiro inválido' }, { status: 400 });
  const sb = await createServerClient();
  const { data, error } = await sb.storage.from('exports').createSignedUrl(`weekly/${name}`, 60, { download: name });
  if (error || !data) return NextResponse.json({ error: 'Cópia não encontrada' }, { status: 404 });
  return NextResponse.redirect(data.signedUrl, { status: 303 });
}
