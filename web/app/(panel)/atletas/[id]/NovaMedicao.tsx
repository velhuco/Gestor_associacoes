'use client';

import { useRouter } from 'next/navigation';
import { useState, useTransition } from 'react';
import { lisbonToday, parsePtNumber, RANGES, validateMeasurement, type MeasurementInput } from '@/lib/measurement';
import { deleteMeasurement, saveMeasurement } from '../actions';
import { Dialog } from '../_components/Dialog';
import ui from '../_components/atletas.module.css';

type Key = 'weight' | 'height' | 'sitting' | 'leg' | 'alavanca';
const empty: Record<Key, string> = { weight: '', height: '', sitting: '', leg: '', alavanca: '' };

export type ExistingMeasurement = {
  id: string; date: string; weightKg: number | null; heightCm: number | null; sittingHeightCm: number | null;
  legLengthCm: number | null; alavanca: number | null; notes: string | null;
};

const text = (n: number | null) => (n === null ? '' : String(Number(n)).replace('.', ','));
const fromExisting = (m: ExistingMeasurement): Record<Key, string> => ({
  weight: text(m.weightKg), height: text(m.heightCm), sitting: text(m.sittingHeightCm), leg: text(m.legLengthCm), alavanca: text(m.alavanca),
});

/** "+ Nova medição", or "Corrigir" for an existing one: weight, height, sitting height at 90º, optional leg length
 *  (and the lever when the club enters it by hand). */
export function NovaMedicao({ athleteId, manualLever, existing }: { athleteId: string; manualLever: boolean; existing?: ExistingMeasurement }) {
  const start0 = () => ({ date: existing?.date ?? lisbonToday(), v: existing ? fromExisting(existing) : empty, notes: existing?.notes ?? '' });
  const [open, setOpen] = useState(false);
  const [date, setDate] = useState(start0().date);
  const [v, setV] = useState(start0().v);
  const [notes, setNotes] = useState(start0().notes);
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [pending, start] = useTransition();
  const router = useRouter();
  const close = () => { const s0 = start0(); setOpen(false); setV(s0.v); setNotes(s0.notes); setErrors({}); setDate(s0.date); };

  const field = (k: Key, label: string, hint: string) => (
    <label>{label}
      <input inputMode="decimal" value={v[k]} onChange={(e) => setV({ ...v, [k]: e.target.value })} placeholder={hint} aria-invalid={!!errors[k]} />
      {errors[k] && <span className="error">{errors[k]}</span>}
    </label>
  );
  const range = (r: readonly [number, number], unit: string) => `${r[0]}–${r[1]} ${unit}`;

  return (
    <>
      {existing
        ? <button type="button" className={`${ui.btn} ${ui.small}`} onClick={() => setOpen(true)}>Corrigir</button>
        : <button type="button" className={`${ui.btn} ${ui.primary} ${ui.small}`} onClick={() => setOpen(true)}>+ Nova medição</button>}
      <Dialog open={open} title={existing ? 'Corrigir medição' : 'Nova medição'} onClose={close}>
        <form className={ui.form} noValidate onSubmit={(e) => {
          e.preventDefault();
          const m: MeasurementInput = {
            date, weightKg: parsePtNumber(v.weight), heightCm: parsePtNumber(v.height), sittingHeightCm: parsePtNumber(v.sitting),
            legLengthCm: parsePtNumber(v.leg), alavancaManual: manualLever ? parsePtNumber(v.alavanca) : null,
          };
          const local = validateMeasurement(m, lisbonToday());
          if (Object.keys(local).length) { setErrors(local); return; }
          start(async () => {
            const r = await saveMeasurement(athleteId, existing?.id ?? null, m, notes);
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

/** "Eliminar" for one measurement, after a confirmation. */
export function EliminarMedicao({ athleteId, id, label }: { athleteId: string; id: string; label: string }) {
  const [open, setOpen] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const router = useRouter();
  const close = () => { setOpen(false); setError(null); };
  return (
    <>
      <button type="button" className={`${ui.btn} ${ui.small}`} onClick={() => setOpen(true)}>Eliminar</button>
      <Dialog open={open} title="Eliminar medição" onClose={close}>
        <p>Eliminar a medição de {label}? Fica registado no histórico.</p>
        {error && <p className="error" role="alert">{error}</p>}
        <div className={ui.actions}>
          <button type="button" className={ui.btn} onClick={close}>Cancelar</button>
          <button type="button" className={`${ui.btn} ${ui.primary}`} disabled={pending} onClick={() => start(async () => {
            const r = await deleteMeasurement(athleteId, id);
            if (r.ok) { close(); router.refresh(); } else setError(r.error);
          })}>{pending ? 'A eliminar…' : 'Eliminar'}</button>
        </div>
      </Dialog>
    </>
  );
}
