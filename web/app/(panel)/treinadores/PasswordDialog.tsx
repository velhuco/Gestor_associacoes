'use client';
import { useId, useState } from 'react';
import { Button } from '@/components/ui/Button';
import s from './page.module.css';

// The temporary password lives only in this component's props: closing the dialog forgets it for good.
export function PasswordDialog({ title, name, password, onClose }: {
  title: string; name: string; password: string; onClose: () => void;
}) {
  const id = useId();
  const [copied, setCopied] = useState<'' | 'ok' | 'fail'>('');

  async function copy() {
    try {
      await navigator.clipboard.writeText(password);
      setCopied('ok');
    } catch {
      setCopied('fail');
    }
  }

  return (
    <div className={s.backdrop}>
      <div className={s.dialog} role="dialog" aria-modal="true" aria-labelledby={`${id}-t`}>
        <h2 id={`${id}-t`} className={s.cardTitle}>{title}</h2>
        <p>{name}: palavra-passe temporária</p>
        <div className="row">
          <code className={s.password} data-testid="temp-password">{password}</code>
          <Button small onClick={copy}>{copied === 'ok' ? 'Copiado' : 'Copiar'}</Button>
        </div>
        {copied === 'fail' && <p className="error" role="alert">Não foi possível copiar. Selecione o texto e copie-o à mão.</p>}
        <p className="muted">Mostrada só uma vez. Entregue-a pessoalmente ao treinador: nenhum email é enviado. Na primeira entrada a app obriga a mudá-la.</p>
        <div className="row"><span className="spacer" /><Button variant="primary" onClick={onClose}>Fechar</Button></div>
      </div>
    </div>
  );
}
