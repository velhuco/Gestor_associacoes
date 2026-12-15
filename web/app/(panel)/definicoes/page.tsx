import QRCode from 'qrcode';
import { Card } from '@/components/ui/Card';
import { ptDate } from '@/lib/format';
import { setupCode } from '@/lib/setup-code';
import { getAdminContext } from '@/lib/auth';
import { createServerClient } from '@/lib/supabase/server';
import { AgeRulesForm } from './AgeRulesForm';
import { SettingsForm } from './SettingsForm';
import s from './definicoes.module.css';

/** '[6,9)' → {min: 6, max: 8} (Postgres returns canonical int4range text). */
function parseRange(r: string | null): { min: number | null; max: number | null } {
  const m = r ? /^\[(\d*),(\d*)\)$/.exec(r) : null;
  if (!m) return { min: null, max: null };
  return { min: m[1] ? Number(m[1]) : null, max: m[2] ? Number(m[2]) - 1 : null };
}

export default async function DefinicoesPage() {
  await getAdminContext();
  const sb = await createServerClient();
  const [clubRes, groupsRes, rulesRes, seasonRes] = await Promise.all([
    sb.from('club_settings').select('club_name, primary_color, group_mode, default_group_id, alavanca_formula').single(),
    sb.from('groups').select('id, name').eq('active', true).order('sort_order'),
    sb.from('group_age_rules').select('group_id, ages'),
    sb.from('seasons').select('name, reference_year, change_date, applied_at').order('reference_year', { ascending: false }).limit(1),
  ]);
  const club = clubRes.data;
  const groups = groupsRes.data ?? [];
  const ruleByGroup = new Map((rulesRes.data ?? []).map((r) => [r.group_id as string, parseRange(r.ages as string)]));
  const season = seasonRes.data?.[0];

  // Only public values: the project URL and its publishable (anon) key.
  const code = setupCode(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!, club?.club_name ?? '');
  const qr = await QRCode.toDataURL(code, { errorCorrectionLevel: 'M', margin: 2, width: 360 });

  return (
    <>
      <h1>Definições do clube</h1>
      {clubRes.error && <p className="error">Não foi possível carregar as definições. Recarregue a página.</p>}
      {club && (
        <Card>
          <SettingsForm
            clubName={club.club_name}
            primaryColor={club.primary_color ?? '#98c43b'}
            groupMode={club.group_mode === 'open' ? 'open' : 'by_group'}
            defaultGroupId={club.default_group_id ?? ''}
            alavanca={club.alavanca_formula ?? 'esquelico'}
            groups={groups}
          />
        </Card>
      )}

      <Card>
        <h2>Ligação da app</h2>
        <p>Os treinadores leem este código na primeira abertura da app (ou colam o texto).</p>
        <div className={s.setup}>
          <img src={qr} alt="Código QR de configuração da app" />
          <div>
            <p className="muted">Código de configuração</p>
            <p className={s.code} data-testid="setup-code">{code}</p>
            <p className="muted">Contém só o endereço público do projeto e a chave publicável, não dá acesso a dados sem conta.
              O código muda se mudar o nome do clube.</p>
          </div>
        </div>
      </Card>

      <Card>
        <h2>Época e regras de idade</h2>
        {season ? (
          <p>Época atual: <b>{season.name}</b> · mudança de época a {ptDate(season.change_date)}
            {season.applied_at ? <> · aplicada a {ptDate(season.applied_at)}</> : null}</p>
        ) : <p className="muted">Ainda não há épocas configuradas.</p>}
        <AgeRulesForm rules={groups.map((g) => ({ id: g.id, name: g.name, ...(ruleByGroup.get(g.id) ?? { min: null, max: null }) }))} />
      </Card>
    </>
  );
}
