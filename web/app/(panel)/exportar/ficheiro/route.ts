import { NextResponse, type NextRequest } from 'next/server';
import { createServerClient } from '@/lib/supabase/server';

// Same-origin bridge to the `export-xlsx` Edge Function, called with the admin's own JWT (no service key here).
export async function POST(req: NextRequest) {
  const body = await req.json().catch(() => ({}));
  const scope = body?.scope;
  if (scope !== 'all' && scope !== 'template') return NextResponse.json({ error: 'Âmbito inválido' }, { status: 400 });

  const sb = await createServerClient();
  const { data: { user } } = await sb.auth.getUser();
  const { data: { session } } = await sb.auth.getSession();
  if (!user || !session) return NextResponse.json({ error: 'Sessão expirada' }, { status: 401 });

  const res = await fetch(`${process.env.NEXT_PUBLIC_SUPABASE_URL}/functions/v1/export-xlsx`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      authorization: `Bearer ${session.access_token}`,
      apikey: process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    },
    body: JSON.stringify({ scope }),
    cache: 'no-store',
  });
  if (!res.ok) {
    const err = await res.json().catch(() => ({} as { error?: string }));
    return NextResponse.json({ error: err.error ?? 'Não foi possível gerar o ficheiro.' }, { status: res.status === 401 ? 401 : 502 });
  }
  return new NextResponse(res.body, {
    headers: {
      'content-type': res.headers.get('content-type') ?? 'application/octet-stream',
      'content-disposition': res.headers.get('content-disposition') ?? 'attachment; filename="exportacao.xlsx"',
      'cache-control': 'no-store',
    },
  });
}
