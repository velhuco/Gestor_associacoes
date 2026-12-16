import type { ActionResult } from '../actions';
import s from '../page.module.css';

export function Result({ state }: { state: ActionResult }) {
  if (!state) return null;
  return state.ok
    ? <p className={s.ok} role="status">{state.message}</p>
    : <p className="error" role="alert">{state.message}</p>;
}
