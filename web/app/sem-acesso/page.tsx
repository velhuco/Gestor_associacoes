import { Card } from '@/components/ui/Card';
import { SignOutButton } from '@/components/SignOutButton';

export default function Page() {
  return (
    <main className="center">
      <Card style={{ maxWidth: 420 }}>
        <h1>Sem acesso</h1>
        <p>A sua conta não tem acesso ao painel. Fale com o administrador do clube.</p>
        <SignOutButton />
      </Card>
    </main>
  );
}
