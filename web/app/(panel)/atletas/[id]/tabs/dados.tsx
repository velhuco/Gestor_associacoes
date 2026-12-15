import type { ReactNode } from 'react';
import { Card } from '@/components/ui/Card';
import { CONSENT_BY_OPTIONS } from '@/lib/athlete-fields';
import { ptDate } from '@/lib/format';
import { DadosForm } from '../DadosForm';
import { MedicalNotes } from '../MedicalNotes';
import { MoveButton } from '../MoveButton';
import s from '../page.module.css';
import ui from '../../_components/atletas.module.css';

export type AthleteRecord = {
  id: string; first_name: string; last_name: string; date_of_birth: string | null; sex: string | null; phone: string | null;
  group_id: string | null; status: string; join_date: string | null; membership_number: string | null; ftp_licence: string | null;
  licence_expiry: string | null; medical_exam_expiry: string | null; emergency_name: string | null; emergency_phone: string | null;
  guardian_name: string | null; guardian_phone: string | null; guardian_relationship: string | null; consent_date: string | null;
  image_consent: boolean | null; consent_by: string | null; level_swim: string | null; level_bike: string | null; level_run: string | null;
  equipment_notes: string | null; notes: string | null; is_member: boolean; in_school: boolean; updated_at: string;
  [key: string]: unknown;
};
export type GroupException = { kind: 'keep' | 'place'; target_group_id: string | null; reason: string };

const dash = (v: unknown) => (v === null || v === undefined || v === '' ? '—' : String(v));
const day = (v: string | null) => (v ? ptDate(v) : '—');
const yesNo = (v: boolean | null) => (v === null ? '—' : v ? 'Sim' : 'Não');

function KV({ rows }: { rows: [string, ReactNode][] }) {
  return (
    <dl className={s.kv}>
      {rows.map(([k, v]) => [<dt key={`${k}-k`}>{k}</dt>, <dd key={`${k}-v`}>{v}</dd>])}
    </dl>
  );
}

export function DadosTab({ athlete: a, priv, groups, exception, editing, saved, anonymised, canMove }: {
  athlete: AthleteRecord; priv: Record<string, unknown> | null; groups: { id: string; name: string; active: boolean }[];
  exception: GroupException | null; editing: boolean; saved: boolean; anonymised: boolean; canMove: boolean;
}) {
  if (editing) return <DadosForm athlete={a} priv={priv ?? {}} />;
  const groupName = (id: string | null) => (id ? groups.find((g) => g.id === id)?.name ?? '—' : '—');
  const p = priv ?? {};
  const exc = exception
    ? exception.kind === 'keep' ? `Manter no grupo: ${exception.reason}` : `Colocar em ${groupName(exception.target_group_id)}: ${exception.reason}`
    : '—';
  return (
    <>
      {saved && <p className={ui.ok} role="status">Alterações guardadas.</p>}
      {anonymised && <p className="muted">Ficha anonimizada: os dados pessoais foram apagados.</p>}
      <div className={s.cards}>
        <Card>
          <h3>Identificação</h3>
          <KV rows={[
            ['Data nasc.', day(a.date_of_birth)], ['Sexo', dash(a.sex)], ['N.º sócio', dash(a.membership_number)],
            ['Data de entrada', day(a.join_date)], ['Sócio / Escola', `${a.is_member ? 'Sim' : 'Não'} / ${a.in_school ? 'Sim' : 'Não'}`],
          ]} />
        </Card>
        <Card>
          <h3>Federação e saúde</h3>
          <KV rows={[
            ['Licença FTP', dash(a.ftp_licence)], ['Validade licença', day(a.licence_expiry)], ['Exame médico', day(a.medical_exam_expiry)],
            ['Notas médicas', anonymised ? '—' : <MedicalNotes id={a.id} />],
          ]} />
        </Card>
        <Card>
          <h3>Contactos</h3>
          <KV rows={[
            ['Contacto principal', dash(a.phone)], ['Encarregado', dash(a.guardian_name)], ['Tel. encarregado', dash(a.guardian_phone)],
            ['Parentesco', dash(a.guardian_relationship)], ['Emergência', [a.emergency_name, a.emergency_phone].filter(Boolean).join(' · ') || '—'],
          ]} />
        </Card>
        <Card>
          <h3>Dados privados</h3>
          <KV rows={[
            ['NIF', dash(p.nif)], ['Morada', dash(p.address)], ['Código postal', dash(p.postal_code)], ['Localidade', dash(p.locality)],
            ['Concelho', dash(p.municipality)], ['Email', dash(p.email)], ['Email encarregado', dash(p.guardian_email)],
          ]} />
        </Card>
        <Card>
          <h3>Consentimentos</h3>
          <KV rows={[
            ['Data', day(a.consent_date)], ['Imagem', yesNo(a.image_consent)],
            ['Dado por', CONSENT_BY_OPTIONS.find((o) => o.value === a.consent_by)?.label ?? '—'],
          ]} />
        </Card>
        <Card>
          <h3>Grupo</h3>
          <KV rows={[['Grupo', <span key="g" data-testid="athlete-group">{a.in_school ? groupName(a.group_id) : 'Sem grupo (só sócio)'}</span>], ['Exceção', exc]]} />
          {!anonymised && canMove && (
            <div style={{ marginTop: 10 }}>
              <MoveButton id={a.id} currentGroupId={a.in_school ? a.group_id : null} groups={groups.filter((g) => g.active)} />
            </div>
          )}
        </Card>
        <Card>
          <h3>Treino</h3>
          <KV rows={[
            ['Nível natação', dash(a.level_swim)], ['Nível ciclismo', dash(a.level_bike)], ['Nível corrida', dash(a.level_run)],
            ['Equipamento', dash(a.equipment_notes)], ['Notas', dash(a.notes)],
          ]} />
        </Card>
      </div>
    </>
  );
}
