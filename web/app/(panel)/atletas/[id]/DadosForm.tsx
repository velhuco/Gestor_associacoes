'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useState, useTransition } from 'react';
import { FIELDS, type Field } from '@/lib/athlete-fields';
import { buildPatch, validatePatch } from '@/lib/athlete-patch';
import { saveAthlete } from '../actions';
import ui from '../_components/atletas.module.css';
import s from './page.module.css';

const SECTIONS: { title: string; keys: string[] }[] = [
  { title: 'Identificação', keys: ['first_name', 'last_name', 'date_of_birth', 'sex', 'status', 'membership_number', 'join_date', 'is_member', 'in_school'] },
  { title: 'Federação e saúde', keys: ['ftp_licence', 'licence_expiry', 'medical_exam_expiry'] },
  { title: 'Contactos', keys: ['phone', 'guardian_name', 'guardian_phone', 'guardian_relationship', 'emergency_name', 'emergency_phone'] },
  { title: 'Dados privados', keys: ['nif', 'address', 'postal_code', 'locality', 'parish', 'municipality', 'district', 'email', 'guardian_email'] },
  { title: 'Consentimentos', keys: ['consent_date', 'image_consent', 'consent_by'] },
  { title: 'Treino', keys: ['level_swim', 'level_bike', 'level_run', 'equipment_notes', 'notes'] },
];
const BY_KEY = new Map(FIELDS.map((f) => [f.key, f]));

function toFormValue(f: Field, v: unknown): string {
  if (f.type === 'bool') return v ? 'true' : 'false';
  if (f.type === 'optbool') return v === true ? 'true' : v === false ? 'false' : '';
  return v === null || v === undefined ? '' : String(v);
}

export function DadosForm({ athlete, priv }: { athlete: Record<string, unknown> & { id: string; updated_at: string }; priv: Record<string, unknown> }) {
  const original = { ...priv, ...athlete };
  const [values, setValues] = useState<Record<string, string>>(
    () => Object.fromEntries(FIELDS.map((f) => [f.key, toFormValue(f, original[f.key])])),
  );
  const [error, setError] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const router = useRouter();
  const set = (k: string, v: string) => setValues((cur) => ({ ...cur, [k]: v }));

  function submit(e: React.FormEvent) {
    e.preventDefault();
    const patch = buildPatch(original, values);
    const invalid = validatePatch(patch);
    if (invalid) { setError(invalid); return; }
    if (!Object.keys(patch).length) { router.push(`/atletas/${athlete.id}`); return; }
    start(async () => {
      const r = await saveAthlete(athlete.id, patch, athlete.updated_at);
      if (r.ok) router.push(`/atletas/${athlete.id}?guardado=1`);
      else setError(r.error);
    });
  }

  function input(f: Field) {
    const v = values[f.key];
    if (f.type === 'bool') {
      return (
        <label key={f.key} className={s.check}>
          <input type="checkbox" checked={v === 'true'} onChange={(e) => set(f.key, e.target.checked ? 'true' : 'false')} /> {f.label}
        </label>
      );
    }
    let control: React.ReactNode;
    if (f.type === 'select' || f.type === 'optbool') {
      const options = f.type === 'optbool' ? [{ value: 'true', label: 'Sim' }, { value: 'false', label: 'Não' }] : f.options!;
      control = (
        <select value={v} onChange={(e) => set(f.key, e.target.value)}>
          {!f.required && <option value="">—</option>}
          {options.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
        </select>
      );
    } else if (f.type === 'textarea') {
      control = <textarea rows={2} value={v} onChange={(e) => set(f.key, e.target.value)} />;
    } else {
      control = <input type={f.type === 'date' ? 'date' : 'text'} value={v} required={f.required} onChange={(e) => set(f.key, e.target.value)} />;
    }
    return <label key={f.key} className={f.type === 'textarea' ? s.wide : undefined}>{f.label}{control}</label>;
  }

  return (
    <form onSubmit={submit}>
      <div className={s.editGrid}>
        {SECTIONS.map((sec) => [
          <h3 key={sec.title} className={s.section}>{sec.title}</h3>,
          ...sec.keys.map((k) => input(BY_KEY.get(k)!)),
        ])}
      </div>
      <p className="muted">O grupo muda-se com “Mudar de grupo…” ou, para um sócio sem grupo, “Pôr num grupo…” (fica registado o motivo). As notas médicas não se editam aqui.</p>
      {error && <p className="error" role="alert">{error}</p>}
      <div className={ui.actions} style={{ justifyContent: 'flex-start' }}>
        <button className={`${ui.btn} ${ui.primary}`} type="submit" disabled={pending}>{pending ? 'A guardar…' : 'Guardar'}</button>
        <Link className={ui.btn} href={`/atletas/${athlete.id}`}>Cancelar</Link>
      </div>
    </form>
  );
}
