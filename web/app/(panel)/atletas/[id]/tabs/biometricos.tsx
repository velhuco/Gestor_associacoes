import { Card } from '@/components/ui/Card';
import { fmtDecimal } from '@/lib/athlete-format';
import { ptDate } from '@/lib/format';
import { createServerClient } from '@/lib/supabase/server';
import s from '../page.module.css';
import { EliminarMedicao, NovaMedicao } from '../NovaMedicao';

type M = {
  id: string; date: string; weight_kg: number | null; height_cm: number | null; sitting_height_cm: number | null; leg_length_cm: number | null;
  leg_length_effective: number | null; imc: number | null; imc_categoria: string | null; indice_cormico: number | null;
  indice_esquelico: number | null; alavanca: number | null; age_at_phv: number | null; notes: string | null;
};

// perna/altura is a ratio (0,48); the other formulas are percentages (93,6).
const alavanca = (v: number | null) => fmtDecimal(v, v !== null && Math.abs(Number(v)) < 2 ? 2 : 1);

export async function BiometricosTab({ id }: { id: string }) {
  const sb = await createServerClient();
  const { data, error } = await sb.from('v_body_measurements')
    .select('id, date, weight_kg, height_cm, sitting_height_cm, leg_length_cm, leg_length_effective, imc, imc_categoria, indice_cormico, indice_esquelico, alavanca, age_at_phv, notes')
    .eq('athlete_id', id).order('date', { ascending: false });
  if (error) return <p className="error">Não foi possível carregar os dados biométricos.</p>;
  const { data: club } = await sb.from('club_settings').select('alavanca_formula').single();
  const manualLever = club?.alavanca_formula === 'manual';
  const add = (
    <div style={{ display: 'flex', justifyContent: 'flex-end', marginBottom: 12 }}>
      <NovaMedicao athleteId={id} manualLever={manualLever} />
    </div>
  );
  const rows = (data ?? []) as M[];
  if (!rows.length) return <>{add}<p className="muted">Sem medições. Registe aqui ou na aplicação do telemóvel.</p></>;
  const last = rows[0];
  return (
    <>
      {add}
      <div className="grid g4">
        <Card className="statcard"><div className="muted">Peso ({ptDate(last.date)})</div><div className="stat">{fmtDecimal(last.weight_kg)} kg</div></Card>
        <Card className="statcard"><div className="muted">Altura</div><div className="stat">{fmtDecimal(last.height_cm)} cm</div></Card>
        <Card className="statcard"><div className="muted">IMC</div><div className="stat">{fmtDecimal(last.imc)}</div><div className="muted">{last.imc_categoria ?? '—'}</div></Card>
        <Card className="statcard"><div className="muted">Idade no PHV</div><div className="stat">{fmtDecimal(last.age_at_phv)}</div></Card>
      </div>
      <div className={s.tableWrap}>
        <table>
          <thead>
            <tr><th>Data</th><th>Peso</th><th>Altura</th><th>Alt. sentado 90º</th><th>Perna</th><th>IMC</th><th>Categoria OMS</th><th>Í. córmico</th><th>Í. esquélico</th><th>Alavanca</th><th>Idade PHV</th><th aria-label="Ações"></th></tr>
          </thead>
          <tbody>
            {rows.map((m) => (
              <tr key={m.id} title={m.notes ?? undefined}>
                <td>{ptDate(m.date)}</td><td>{fmtDecimal(m.weight_kg)}</td><td>{fmtDecimal(m.height_cm)}</td>
                <td>{fmtDecimal(m.sitting_height_cm)}</td><td>{fmtDecimal(m.leg_length_effective)}</td><td>{fmtDecimal(m.imc)}</td>
                <td>{m.imc_categoria ?? '—'}</td><td>{fmtDecimal(m.indice_cormico)}</td><td>{fmtDecimal(m.indice_esquelico)}</td>
                <td>{alavanca(m.alavanca)}</td><td>{fmtDecimal(m.age_at_phv)}</td>
                <td><div style={{ display: 'flex', gap: 6 }}>
                  <NovaMedicao athleteId={id} manualLever={manualLever} existing={{
                    id: m.id, date: m.date, weightKg: m.weight_kg, heightCm: m.height_cm, sittingHeightCm: m.sitting_height_cm,
                    legLengthCm: m.leg_length_cm, alavanca: manualLever ? m.alavanca : null, notes: m.notes,
                  }} />
                  <EliminarMedicao athleteId={id} id={m.id} label={ptDate(m.date)} />
                </div></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="muted">Peso em kg, medidas em cm. Igual ao separador da aplicação.</p>
    </>
  );
}
