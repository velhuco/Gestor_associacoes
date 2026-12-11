'use client';
import { useSearchParams } from 'next/navigation';
import { Suspense, useEffect, useState, type FormEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { Field } from '@/components/ui/Field';
import { createBrowserClient } from '@/lib/supabase/browser';
import { safeReturnPath } from '@/lib/return-path';
import s from '../entrar.module.css';

type Enrol = { factorId: string; qr: string; secret: string };

function Totp() {
  const voltar = safeReturnPath(useSearchParams().get('voltar'));
  const [factorId, setFactorId] = useState<string | null>(null);
  const [enrol, setEnrol] = useState<Enrol | null>(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const sb = createBrowserClient();
    (async () => {
      const { data, error } = await sb.auth.mfa.listFactors();
      if (error) { setError('Não foi possível verificar a conta. Entre de novo.'); return; }
      const verified = data.totp.find((f) => f.status === 'verified');
      if (verified) { setFactorId(verified.id); return; }
      // Leftover unverified factors from an abandoned enrolment would block a new one.
      for (const f of data.all.filter((f) => f.factor_type === 'totp' && f.status !== 'verified')) {
        await sb.auth.mfa.unenroll({ factorId: f.id });
      }
      const en = await sb.auth.mfa.enroll({ factorType: 'totp', friendlyName: 'Painel' });
      if (en.error) { setError('Não foi possível iniciar a configuração. Tente de novo.'); return; }
      setFactorId(en.data.id);
      setEnrol({ factorId: en.data.id, qr: en.data.totp.qr_code, secret: en.data.totp.secret });
    })();
  }, []);

  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!factorId) return;
    setBusy(true); setError('');
    const code = String(new FormData(e.currentTarget).get('code')).replace(/\s/g, '');
    const { error } = await createBrowserClient().auth.mfa.challengeAndVerify({ factorId, code });
    setBusy(false);
    if (error) { setError('Código inválido. Confirme a hora do telemóvel e tente de novo.'); return; }
    // Full load: the session is now aal2, and the client router may still hold the earlier
    // redirect of this path to /entrar/totp.
    window.location.replace(voltar);
  }

  return (
    <Card className={s.box}>
      <h1>Verificação em dois passos</h1>
      {enrol ? (
        <>
          <p>Leia este código QR com a aplicação autenticadora do seu telemóvel (Google Authenticator, Microsoft Authenticator…).</p>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img className={s.qr} src={enrol.qr} alt="Código QR" />
          <p className="muted">Ou escreva este código na aplicação:</p>
          <p className={s.secret} data-testid="totp-secret">{enrol.secret}</p>
        </>
      ) : (
        <p>Escreva o código de 6 dígitos da aplicação autenticadora.</p>
      )}
      <form onSubmit={submit}>
        <Field label="Código de 6 dígitos" name="code" inputMode="numeric" autoComplete="one-time-code" pattern="[0-9 ]{6,7}" required />
        {error && <p className="error" role="alert">{error}</p>}
        <Button variant="primary" type="submit" disabled={busy || !factorId} className={s.go}>Confirmar</Button>
      </form>
    </Card>
  );
}

export default function Page() {
  return <main className="center"><Suspense><Totp /></Suspense></main>;
}
