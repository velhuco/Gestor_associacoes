'use client';
import { useActionState, useTransition, type FormEvent } from 'react';
import type { ActionResult } from '../actions';

type FormAction = (prev: ActionResult, fd: FormData) => Promise<ActionResult>;

// Runs a server action from onSubmit so React does not reset the form: on a validation error the admin
// keeps what they typed. Returns the last result, the submit handler, a direct runner and the pending flag.
export function useFormAction(action: FormAction) {
  const [state, run, pending] = useActionState(action, null);
  const [, startTransition] = useTransition();
  const submit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const submitter = (e.nativeEvent as SubmitEvent).submitter as HTMLElement | null;
    const fd = new FormData(e.currentTarget, submitter);
    startTransition(() => run(fd));
  };
  const runWith = (fd: FormData) => startTransition(() => run(fd));
  return { state, submit, runWith, pending };
}
