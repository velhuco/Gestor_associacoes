import type { ButtonHTMLAttributes } from 'react';
import s from './ui.module.css';

type Props = ButtonHTMLAttributes<HTMLButtonElement> & { variant?: 'primary' | 'default'; small?: boolean };

export function Button({ variant = 'default', small, className, ...rest }: Props) {
  const cls = [s.btn, variant === 'primary' && s.primary, small && s.small, className].filter(Boolean).join(' ');
  return <button className={cls} {...rest} />;
}
