import { Card } from '@/components/ui/Card';
import { getAdminContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { formatAges } from './ages';
import { Coaches, type CoachRow } from './Coaches';
import { Groups, type GroupRow } from './Groups';
import s from './page.module.css';

export default async function TreinadoresPage() {
  const ctx = await getAdminContext();
  const sb = await createServerClient();
  const [profRes, groupsRes, cgRes, rulesRes, escRes, clubRes] = await Promise.all([
    sb.from('profiles').select('id, full_name, email, role, active, must_change_password, biometric_mode, app_version'),
    sb.from('groups').select('id, name').eq('active', true).order('sort_order').order('name'),
    sb.from('coach_groups').select('coach_id, group_id'),
    sb.from('group_age_rules').select('group_id, ages'),
    sb.from('escaloes').select('name, ages').order('sort_order'),
    sb.from('club_settings').select('default_group_id').single(),
  ]);
  const groups = groupsRes.data ?? [];
  const counts = await Promise.all(groups.map((g) =>
    sb.from('athletes').select('id', { count: 'exact', head: true }).eq('group_id', g.id).neq('status', 'inactive')));

  const groupsOf = new Map<string, string[]>();
  const coachesOf = new Map<string, string[]>();
  const nameOf = new Map((profRes.data ?? []).map((p) => [p.id, p.full_name || p.email || '—']));
  for (const cg of cgRes.data ?? []) {
    groupsOf.set(cg.coach_id, [...(groupsOf.get(cg.coach_id) ?? []), cg.group_id]);
    coachesOf.set(cg.group_id, [...(coachesOf.get(cg.group_id) ?? []), nameOf.get(cg.coach_id) ?? '—']);
  }
  const ageOf = new Map((rulesRes.data ?? []).map((r) => [r.group_id, r.ages as string]));

  const coaches: CoachRow[] = (profRes.data ?? []).map((p) => ({
    id: p.id,
    name: p.full_name || p.email || '—',
    email: p.email ?? '',
    role: p.role,
    active: p.active,
    mustChangePassword: p.must_change_password,
    biometric: p.biometric_mode,
    appVersion: p.app_version,
    groupIds: groupsOf.get(p.id) ?? [],
  })).sort((a, b) => (a.role === b.role ? 0 : a.role === 'coach' ? -1 : 1) || a.name.localeCompare(b.name, 'pt'));

  const groupRows: GroupRow[] = groups.map((g, i) => ({
    id: g.id,
    name: g.name,
    ages: ageOf.get(g.id) ?? null,
    coaches: (coachesOf.get(g.id) ?? []).sort((a, b) => a.localeCompare(b, 'pt')),
    athletes: counts[i].count ?? 0,
    isDefault: clubRes.data?.default_group_id === g.id,
  }));

  return (
    <>
      <h1>Treinadores e grupos</h1>
      {(profRes.error || groupsRes.error) && <p className="error">Não foi possível carregar os dados. Recarregue a página.</p>}
      <div className={`grid g2 ${s.layout}`}>
        <div>
          <Coaches coaches={coaches} groups={groups} selfId={ctx.userId} />
        </div>
        <div>
          <Groups groups={groupRows} openMode={ctx.groupMode === 'open'} />
          <Card>
            <h2 className={s.cardTitle}>Escalões FTP <span className="muted">(informativo)</span></h2>
            <table>
              <thead><tr><th>Escalão</th><th>Idades</th></tr></thead>
              <tbody>
                {(escRes.data ?? []).map((e) => (
                  <tr key={e.name}><td>{e.name}</td><td>{formatAges(e.ages as string)}</td></tr>
                ))}
              </tbody>
            </table>
            {(escRes.data ?? []).length === 0 && <p className="muted">Sem escalões definidos.</p>}
          </Card>
        </div>
      </div>
    </>
  );
}
