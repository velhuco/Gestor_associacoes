'use client';

// Dialogs for Cronometragem and Testes: "+ Novo resultado", "+ Nova avaliação", and per row "Corrigir" / "Eliminar".
import { useRouter } from 'next/navigation';
import { type ReactNode, useState, useTransition } from 'react';
import type { TestUnit } from '@/lib/athlete-format';
import { segmentLabel } from '@/lib/format';
import { lisbonToday } from '@/lib/measurement';
import { ASSESSMENT_SEGMENTS, formatHint, RACE_TIMES, type RaceInput, secondsToInput, valueToInput } from '@/lib/results';
import { deleteResult, type FormResult, type ResultKind, saveAssessment, saveRace, saveTestResult } from '../resultados-actions';
import { Dialog } from '../_components/Dialog';
import ui from '../_components/atletas.module.css';

type Errors = Record<string, string>;

/** Open/close, pending and errors shared by the three forms; `reset` puts the fields back as they started. */
function useDialogForm(reset: () => void) {
  const [open, setOpen] = useState(false);
  const [errors, setErrors] = useState<Errors>({});
  const [pending, start] = useTransition();
  const router = useRouter();
  const close = () => { setOpen(false); setErrors({}); reset(); };
  const submit = (run: () => Promise<FormResult>) => start(async () => {
    const r = await run();
    if (r.ok) { close(); router.refresh(); } else setErrors(r.errors);
  });
  return { open, setOpen, errors, pending, close, submit };
}

function Opener({ editing, label, onClick }: { editing: boolean; label: string; onClick: () => void }) {
  return editing
    ? <button type="button" className={`${ui.btn} ${ui.small}`} onClick={onClick}>Corrigir</button>
    : <button type="button" className={`${ui.btn} ${ui.primary} ${ui.small}`} onClick={onClick}>{label}</button>;
}

function Actions({ pending, close, errors }: { pending: boolean; close: () => void; errors: Errors }) {
  return (
    <>
      {errors.form && <p className="error" role="alert">{errors.form}</p>}
      <div className={ui.actions}>
        <button type="button" className={ui.btn} onClick={close}>Cancelar</button>
        <button type="submit" className={`${ui.btn} ${ui.primary}`} disabled={pending}>{pending ? 'A guardar…' : 'Guardar'}</button>
      </div>
    </>
  );
}

function Field({ label, error, children }: { label: string; error?: string; children: ReactNode }) {
  return <label>{label}{children}{error && <span className="error">{error}</span>}</label>;
}

const grid = { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(150px, 1fr))', gap: '0 12px' } as const;

// ---- Cronometragem ----

export type ExistingRace = {
  id: string; date: string; event_name: string; distance: string | null; category: string | null;
  overall_seconds: number | null; swim_seconds: number | null; t1_seconds: number | null; bike_seconds: number | null;
  t2_seconds: number | null; run_seconds: number | null; position_overall: number | null; position_category: number | null; notes: string | null;
};

function raceStart(r?: ExistingRace): RaceInput & { notes: string } {
  return {
    date: r?.date ?? lisbonToday(), eventName: r?.event_name ?? '', distance: r?.distance ?? '', category: r?.category ?? '',
    overall: secondsToInput(r?.overall_seconds), swim: secondsToInput(r?.swim_seconds), t1: secondsToInput(r?.t1_seconds),
    bike: secondsToInput(r?.bike_seconds), t2: secondsToInput(r?.t2_seconds), run: secondsToInput(r?.run_seconds),
    positionOverall: r?.position_overall ? String(r.position_overall) : '', positionCategory: r?.position_category ? String(r.position_category) : '',
    notes: r?.notes ?? '',
  };
}

export function ProvaDialog({ athleteId, existing }: { athleteId: string; existing?: ExistingRace }) {
  const [v, setV] = useState(() => raceStart(existing));
  const f = useDialogForm(() => setV(raceStart(existing)));
  const text = (k: keyof typeof v, label: string, hint?: string) => (
    <Field label={label} error={f.errors[k]}>
      <input value={v[k]} placeholder={hint} aria-invalid={!!f.errors[k]} onChange={(e) => setV({ ...v, [k]: e.target.value })} />
    </Field>
  );
  return (
    <>
      <Opener editing={!!existing} label="+ Novo resultado" onClick={() => f.setOpen(true)} />
      <Dialog open={f.open} title={existing ? 'Corrigir resultado' : 'Novo resultado de prova'} onClose={f.close}>
        <form className={ui.form} noValidate onSubmit={(e) => {
          e.preventDefault();
          const { notes, ...input } = v;
          f.submit(() => saveRace(athleteId, existing?.id ?? null, input, notes));
        }}>
          {text('eventName', 'Prova', 'Ex.: Triatlo Jovem de Viseu')}
          <div style={grid}>
            <Field label="Data" error={f.errors.date}>
              <input type="date" value={v.date} max={lisbonToday()} aria-invalid={!!f.errors.date} onChange={(e) => setV({ ...v, date: e.target.value })} />
            </Field>
            {text('distance', 'Distância', 'Ex.: Super Sprint')}
            {text('category', 'Escalão', 'Ex.: Infantis')}
          </div>
          <div style={grid}>
            {RACE_TIMES.map(([k, , label]) => <div key={k}>{text(k, label, 'm:ss,d')}</div>)}
          </div>
          <div style={grid}>
            {text('positionOverall', 'Class. geral')}
            {text('positionCategory', 'Class. escalão')}
          </div>
          <label>Notas<textarea rows={2} value={v.notes} onChange={(e) => setV({ ...v, notes: e.target.value })} /></label>
          <Actions pending={f.pending} close={f.close} errors={f.errors} />
        </form>
      </Dialog>
    </>
  );
}

// ---- Testes ----

export type CatalogTest = { id: string; name: string; unit: TestUnit };
export type ExistingTestResult = { id: string; test_id: string; date: string; value: number; notes: string | null };

export function ResultadoTesteDialog({ athleteId, tests, existing }: { athleteId: string; tests: CatalogTest[]; existing?: ExistingTestResult }) {
  const unitOf = (id: string) => tests.find((t) => t.id === id)?.unit ?? 'time';
  const startV = () => ({
    testId: existing?.test_id ?? '', date: existing?.date ?? lisbonToday(),
    value: existing ? valueToInput(existing.value, unitOf(existing.test_id)) : '', notes: existing?.notes ?? '',
  });
  const [v, setV] = useState(startV);
  const f = useDialogForm(() => setV(startV()));
  const unit = unitOf(v.testId);
  return (
    <>
      <Opener editing={!!existing} label="+ Novo resultado" onClick={() => f.setOpen(true)} />
      <Dialog open={f.open} title={existing ? 'Corrigir resultado' : 'Novo resultado de teste'} onClose={f.close}>
        <form className={ui.form} noValidate onSubmit={(e) => {
          e.preventDefault();
          f.submit(() => saveTestResult(athleteId, existing?.id ?? null, { testId: v.testId, date: v.date, value: v.value }, v.notes));
        }}>
          <Field label="Teste" error={f.errors.testId}>
            <select value={v.testId} aria-invalid={!!f.errors.testId} onChange={(e) => setV({ ...v, testId: e.target.value })}>
              <option value="">Escolha…</option>
              {tests.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}
            </select>
          </Field>
          <Field label="Data" error={f.errors.date}>
            <input type="date" value={v.date} max={lisbonToday()} aria-invalid={!!f.errors.date} onChange={(e) => setV({ ...v, date: e.target.value })} />
          </Field>
          <Field label="Resultado" error={f.errors.value}>
            <input value={v.value} inputMode={unit === 'time' ? 'text' : 'decimal'} placeholder={formatHint(unit)} aria-invalid={!!f.errors.value}
              onChange={(e) => setV({ ...v, value: e.target.value })} />
          </Field>
          <label>Notas<textarea rows={2} value={v.notes} onChange={(e) => setV({ ...v, notes: e.target.value })} /></label>
          <Actions pending={f.pending} close={f.close} errors={f.errors} />
        </form>
      </Dialog>
    </>
  );
}

export type ExistingAssessment = { id: string; date: string; segment: string; score: number; comment: string | null };

export function AvaliacaoDialog({ athleteId, existing }: { athleteId: string; existing?: ExistingAssessment }) {
  const startV = () => ({
    date: existing?.date ?? lisbonToday(), segment: existing?.segment ?? '', score: existing ? String(existing.score) : '', comment: existing?.comment ?? '',
  });
  const [v, setV] = useState(startV);
  const f = useDialogForm(() => setV(startV()));
  return (
    <>
      <Opener editing={!!existing} label="+ Nova avaliação" onClick={() => f.setOpen(true)} />
      <Dialog open={f.open} title={existing ? 'Corrigir avaliação' : 'Nova avaliação'} onClose={f.close}>
        <form className={ui.form} noValidate onSubmit={(e) => {
          e.preventDefault();
          f.submit(() => saveAssessment(athleteId, existing?.id ?? null, { date: v.date, segment: v.segment, score: Number(v.score) }, v.comment));
        }}>
          <Field label="Segmento" error={f.errors.segment}>
            <select value={v.segment} aria-invalid={!!f.errors.segment} onChange={(e) => setV({ ...v, segment: e.target.value })}>
              <option value="">Escolha…</option>
              {ASSESSMENT_SEGMENTS.map((s) => <option key={s} value={s}>{segmentLabel(s)}</option>)}
            </select>
          </Field>
          <Field label="Data" error={f.errors.date}>
            <input type="date" value={v.date} max={lisbonToday()} aria-invalid={!!f.errors.date} onChange={(e) => setV({ ...v, date: e.target.value })} />
          </Field>
          <Field label="Avaliação (1 a 5)" error={f.errors.score}>
            <select value={v.score} aria-invalid={!!f.errors.score} onChange={(e) => setV({ ...v, score: e.target.value })}>
              <option value="">Escolha…</option>
              {[1, 2, 3, 4, 5].map((n) => <option key={n} value={n}>{n}</option>)}
            </select>
          </Field>
          <label>Comentário<textarea rows={2} value={v.comment} onChange={(e) => setV({ ...v, comment: e.target.value })} /></label>
          <Actions pending={f.pending} close={f.close} errors={f.errors} />
        </form>
      </Dialog>
    </>
  );
}

// ---- Eliminar ----

const WHAT: Record<ResultKind, string> = { prova: 'o resultado de prova', teste: 'o resultado de teste', avaliacao: 'a avaliação' };

export function EliminarResultado({ kind, athleteId, id, label }: { kind: ResultKind; athleteId: string; id: string; label: string }) {
  const [open, setOpen] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const router = useRouter();
  const close = () => { setOpen(false); setError(null); };
  return (
    <>
      <button type="button" className={`${ui.btn} ${ui.small}`} onClick={() => setOpen(true)}>Eliminar</button>
      <Dialog open={open} title="Eliminar" onClose={close}>
        <p>Eliminar {WHAT[kind]} de {label}? Fica registado no histórico.</p>
        {error && <p className="error" role="alert">{error}</p>}
        <div className={ui.actions}>
          <button type="button" className={ui.btn} onClick={close}>Cancelar</button>
          <button type="button" className={`${ui.btn} ${ui.primary}`} disabled={pending} onClick={() => start(async () => {
            const r = await deleteResult(kind, athleteId, id);
            if (r.ok) { close(); router.refresh(); } else setError(r.error);
          })}>{pending ? 'A eliminar…' : 'Eliminar'}</button>
        </div>
      </Dialog>
    </>
  );
}
