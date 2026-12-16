// Turns the season_change_preview rows and the admin's ticks into the arguments of apply_season_change.

export type PreviewRow = {
  athlete_id: string;
  athlete_name: string;
  current_group_id: string | null;
  proposed_group_id: string | null;
  age: number | null;
  kind: 'move' | 'exception' | 'no_rule';
  exception_id: string | null;
  exception_reason: string | null;
};

export type Decision = { checked: boolean; reason: string };

export type SeasonChange =
  | { ok: true; moves: { athlete_id: string; group_id: string }[]; newExceptions: { athlete_id: string; kind: 'keep'; reason: string }[]; endExceptions: string[] }
  | { ok: false; missingReason: string[] };

/** Age moves are proposed (ticked); last season's exceptions are kept (unticked). */
export function defaultChecked(r: PreviewRow): boolean {
  return r.kind === 'move';
}

export function buildSeasonChange(rows: PreviewRow[], decisions: Record<string, Decision | undefined>): SeasonChange {
  const moves: { athlete_id: string; group_id: string }[] = [];
  const newExceptions: { athlete_id: string; kind: 'keep'; reason: string }[] = [];
  const endExceptions: string[] = [];
  const missingReason: string[] = [];
  for (const r of rows) {
    if (r.kind === 'no_rule' || !r.proposed_group_id) continue;
    const d = decisions[r.athlete_id];
    const checked = d?.checked ?? defaultChecked(r);
    if (checked) {
      moves.push({ athlete_id: r.athlete_id, group_id: r.proposed_group_id });
      if (r.kind === 'exception' && r.exception_id) endExceptions.push(r.exception_id);
    } else if (r.kind === 'move') {
      const reason = (d?.reason ?? '').trim();
      if (!reason) missingReason.push(r.athlete_name);
      else newExceptions.push({ athlete_id: r.athlete_id, kind: 'keep', reason });
    }
  }
  if (missingReason.length) return { ok: false, missingReason };
  return { ok: true, moves, newExceptions, endExceptions };
}
