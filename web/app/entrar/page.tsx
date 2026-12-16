'use client';
import { useSearchParams } from 'next/navigation';
import { Suspense, useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { Field } from '@/components/ui/Field';
import { createBrowserClient } from '@/lib/supabase/browser';
import { safeReturnPath } from '@/lib/return-path';
import s from './entrar.module.css';

function SignIn() {
  const voltar = safeReturnPath(useSearchParams().get('voltar'));
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setBusy(true); setError('');
    const f = new FormData(e.currentTarget);
    const { error } = await createBrowserClient().auth.signInWithPassword({
      email: String(f.get('email')), password: String(f.get('password')),
    });
    setBusy(false);
    if (error) { setError('Email ou palavra-passe errados.'); return; }
    // Full load so the new session cookie is used; the proxy then sends the user on to TOTP or /sem-acesso.
    window.location.replace(voltar);
  }

  return (
    <Card className={s.box}>
      <h1>Gestor de Atletas</h1>
      <p className="muted">Painel do clube, para administradores e treinadores.</p>
      <form onSubmit={submit}>
        <Field label="Email" name="email" type="email" autoComplete="username" required />
        <Field label="Palavra-passe" name="password" type="password" autoComplete="current-password" required />
        {error && <p className="error" role="alert">{error}</p>}
        <Button variant="primary" type="submit" disabled={busy} className={s.go}>Entrar</Button>
      </form>
      <p className="muted">As contas são criadas pelo administrador. Não é enviado nenhum email.</p>
    </Card>
  );
}

export default function Page() {
  return <main className="center"><Suspense><SignIn /></Suspense></main>;
}
