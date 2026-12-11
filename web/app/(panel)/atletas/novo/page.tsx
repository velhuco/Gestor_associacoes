import Link from 'next/link';
import { Card } from '@/components/ui/Card';
import { getAdminContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { NovoForm } from './NovoForm';

export default async function NovoAtletaPage() {
  const ctx = await getAdminContext();
  const sb = await createServerClient();
  const { data } = await sb.from('groups').select('id, name').eq('active', true).order('sort_order');
  return (
    <>
      <p className="muted"><Link href="/atletas">Atletas</Link> › Novo atleta</p>
      <h1>Novo atleta</h1>
      <Card>
        <NovoForm groups={data ?? []} openMode={ctx.groupMode === 'open'} />
      </Card>
      <p className="muted">Os restantes dados (licença, contactos, dados privados) preenchem-se na ficha, em “Editar”.</p>
    </>
  );
}
