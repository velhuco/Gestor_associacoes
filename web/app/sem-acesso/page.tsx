import { Card } from '@/components/ui/Card';
import { SignOutButton } from '@/components/SignOutButton';

export default function Page() {
  return (
    <main className="center">
      <Card style={{ maxWidth: 420 }}>
        <h1>Sem acesso</h1>
        <p>Este painel é só para administradores. Use a aplicação no telemóvel.</p>
        <SignOutButton />
      </Card>
    </main>
  );
}
