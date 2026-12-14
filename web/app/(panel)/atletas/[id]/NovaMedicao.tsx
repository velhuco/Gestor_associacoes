'use client';

import { useRouter } from 'next/navigation';
import { useState, useTransition } from 'react';
import { lisbonToday, parsePtNumber, RANGES, validateMeasurement, type MeasurementInput } from '@/lib/measurement';
import { addMeasurement } from '../actions';
import { Dialog } from '../_components/Dialog';
import ui from '../_components/atletas.module.css';

type Key = 'weight' | 'height' | 'sitting' | 'leg' | 'alavanca';
const empty: Record<Key, string> = { weight: '', height: '', sitting: '', leg: '', alavanca: '' };

/** "+ Nova medição": weight, height, sitting height at 90º, optional leg length (and the lever when the club enters it by hand). */
export function NovaMedicao({ athleteId, manualLever }: { athleteId: string; manualLever: boolean }) {
  const [open, setOpen] = useState(false);
  const [date, setDate] = useState(lisbonToday());
  const [v, setV] = useState(empty);
  const [notes, setNotes] = useState('');
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [pending, start] = useTransition();
  const router = useRouter();
  const close = () => { setOpen(false); setV(empty); setNotes(''); setErrors({}); setDate(lisbonToday()); };

  const field = (k: Key, label: string, hint: string) => (
    <label>{label}
      <input inputMode="decimal" value={v[k]} onChange={(e) => setV({ ...v, [k]: e.target.value })} placeholder={hint} aria-invalid={!!errors[k]} />
      {errors[k] && <span className="error">{errors[k]}</span>}
    </label>
  );
  const range = (r: readonly [number, number], unit: string) => `${r[0]}–${r[1]} ${unit}`;

  return (
    <>
      <button type="button" className={`${ui.btn} ${ui.primary} ${ui.small}`} onClick={() => setOpen(true)}>+ Nova medição</button>
      <Dialog open={open} title="Nova medição" onClose={close}>
        <form className={ui.form} noValidate onSubmit={(e) => {
          e.preventDefault();
          const m: MeasurementInput = {
            date, weightKg: parsePtNumber(v.weight), heightCm: parsePtNumber(v.height), sittingHeightCm: parsePtNumber(v.sitting),
            legLengthCm: parsePtNumber(v.leg), alavancaManual: manualLever ? parsePtNumber(v.alavanca) : null,
          };
          const local = validateMeasurement(m, lisbonToday());
          if (Object.keys(local).length) { setErrors(local); return; }
          start(async () => {
            const r = await addMeasurement(athleteId, m, notes);
            if (r.ok) { close(); router.refresh(); } else setErrors(r.errors);
          });
        }}>
          <label>Data
            <input type="date" value={date} max={lisbonToday()} onChange={(e) => setDate(e.target.value)} aria-invalid={!!errors.date} />
            {errors.date && <span className="error">{errors.date}</span>}
          </label>
          {field('weight', 'Peso (kg)', range(RANGES.weight, 'kg'))}
          {field('height', 'Altura (cm)', range(RANGES.height, 'cm'))}
          {field('sitting', 'Altura sentado 90º (cm)', range(RANGES.sitting, 'cm'))}
          {field('leg', 'Comprimento da perna (cm, opcional)', 'Se ficar vazio: altura − altura sentado')}
          {manualLever && field('alavanca', 'Alavanca (manual)', 'Valor medido pelo treinador')}
          <label>Notas<textarea rows={2} value={notes} onChange={(e) => setNotes(e.target.value)} /></label>
          {!manualLever && <p className="muted">A alavanca é calculada a partir destas medidas, com a fórmula do clube.</p>}
          {errors.form && <p className="error" role="alert">{errors.form}</p>}
          <div className={ui.actions}>
            <button type="button" className={ui.btn} onClick={close}>Cancelar</button>
            <button type="submit" className={`${ui.btn} ${ui.primary}`} disabled={pending}>{pending ? 'A guardar…' : 'Guardar'}</button>
          </div>
        </form>
      </Dialog>
    </>
  );
}
