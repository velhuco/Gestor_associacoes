'use client';
import { Button } from '@/components/ui/Button';
import { generateForm } from '../actions';
import s from '../page.module.css';
import { Result } from './Result';
import { useFormAction } from './useFormAction';

// Creates the sessions of the timetable now (the nightly job does the next 14 days on its own).
export function GenerateForm({ from, to }: { from: string; to: string }) {
  const { state, submit, pending } = useFormAction(generateForm);
  return (
    <div>
      <form className={s.generate} onSubmit={submit}>
        <label>Gerar desde<input type="date" name="from" defaultValue={from} required /></label>
        <label>Gerar até<input type="date" name="to" defaultValue={to} required /></label>
        <Button type="submit" disabled={pending}>Gerar treinos</Button>
      </form>
      <Result state={state} />
    </div>
  );
}
