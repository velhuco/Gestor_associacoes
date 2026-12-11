// Attendance summary of one athlete, as on the app's "Assiduidade" tab: rate = (presente + prova) / every mark.

export type AttendanceStatus = 'present' | 'absent' | 'excused' | 'race';
export type AttendanceSummary = { present: number; absent: number; excused: number; race: number; total: number; rate: number | null };

export const ATTENDANCE_LABEL: Record<AttendanceStatus, string> = {
  present: 'Presente', absent: 'Falta', excused: 'Justificada', race: 'Prova',
};
export const ATTENDANCE_CODE: Record<AttendanceStatus, string> = { present: 'P', absent: 'F', excused: 'J', race: 'Pr' };

export function summariseAttendance(marks: { status: AttendanceStatus }[]): AttendanceSummary {
  const s = { present: 0, absent: 0, excused: 0, race: 0 };
  for (const m of marks) s[m.status] += 1;
  const total = marks.length;
  return { ...s, total, rate: total ? (s.present + s.race) / total : null };
}

export function fmtRate(rate: number | null): string {
  return rate === null ? '—' : `${Math.round(rate * 100)}%`;
}

export type Season = { name: string; change_date: string };

/** The season in force on `today` (latest change_date on or before it) and where the next one starts, if known. */
export function currentSeason(seasons: Season[], today: string): { name: string; from: string; to: string | null } | null {
  const sorted = [...seasons].sort((a, b) => a.change_date.localeCompare(b.change_date));
  let idx = -1;
  sorted.forEach((s, i) => { if (s.change_date <= today) idx = i; });
  if (idx < 0) return null;
  return { name: sorted[idx].name, from: sorted[idx].change_date, to: sorted[idx + 1]?.change_date ?? null };
}
