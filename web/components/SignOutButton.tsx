'use client';
import { useRouter } from 'next/navigation';
import { createBrowserClient } from '@/lib/supabase/browser';

export function SignOutButton({ className }: { className?: string }) {
  const router = useRouter();
  return (
    <button type="button" className={className} onClick={async () => {
      await createBrowserClient().auth.signOut();
      router.replace('/entrar');
      router.refresh();
    }}>Sair</button>
  );
}
