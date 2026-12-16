-- Body measurements (Dados biométricos) with server-side indices, configurable "Alavanca",
-- and the attendance status "prova" (at a race instead of training).

alter type public.attendance_status add value if not exists 'race';

alter table public.club_settings
  add column alavanca_formula text not null default 'esquelico'
  check (alavanca_formula in ('esquelico', 'perna_altura', 'manual'));
comment on column public.club_settings.alavanca_formula is
  'Alavanca: esquelico = (altura - altura sentado) / altura sentado x 100 (Manouvrier); perna_altura = perna / altura; manual = introduzida pelo treinador';

create table public.body_measurements (
  id uuid primary key default gen_random_uuid(),
  athlete_id uuid not null references public.athletes(id) on delete cascade,
  date date not null,
  weight_kg numeric(5,2) check (weight_kg between 10 and 200),
  height_cm numeric(5,1) check (height_cm between 80 and 230),
  leg_length_cm numeric(5,1) check (leg_length_cm between 30 and 130),
  sitting_height_cm numeric(5,1) check (sitting_height_cm between 40 and 130),
  alavanca_manual numeric,
  notes text,
  recorded_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  unique (athlete_id, date),
  check (sitting_height_cm is null or height_cm is null or sitting_height_cm < height_cm),
  check (leg_length_cm is null or height_cm is null or leg_length_cm < height_cm),
  check (num_nonnulls(weight_kg, height_cm, leg_length_cm, sitting_height_cm, alavanca_manual) > 0)
);
comment on column public.body_measurements.sitting_height_cm is 'Altura sentado a 90º: topo da cabeça ao assento (cm)';
create index body_measurements_athlete_idx on public.body_measurements(athlete_id, date);

alter table public.body_measurements enable row level security;
create policy bm_select on public.body_measurements for select to authenticated using (is_staff());
create policy bm_write on public.body_measurements for all to authenticated
  using (is_own_group(athlete_group(athlete_id))) with check (is_own_group(athlete_group(athlete_id)));
revoke all on public.body_measurements from anon;
create trigger audit after insert or update or delete on public.body_measurements
  for each row execute function public.audit_row();

-- Indices are computed, never typed: IMC (no category: adult cut-offs do not apply to children),
-- índice córmico, índice esquélico (Manouvrier), perna/altura, and "Alavanca" per club setting.
create view public.v_body_measurements with (security_invoker = true) as
with m as (
  select b.*, coalesce(b.leg_length_cm, b.height_cm - b.sitting_height_cm) as leg_eff
  from body_measurements b
)
select m.id, m.athlete_id, m.date, m.weight_kg, m.height_cm, m.leg_length_cm, m.sitting_height_cm, m.notes,
       m.leg_eff::numeric(5,1) as leg_length_effective,
       round(m.weight_kg / (m.height_cm / 100) ^ 2, 1) as imc,
       round(m.sitting_height_cm / m.height_cm * 100, 1) as indice_cormico,
       round((m.height_cm - m.sitting_height_cm) / m.sitting_height_cm * 100, 1) as indice_esquelico,
       round(m.leg_eff / m.height_cm, 2) as perna_altura,
       case (select alavanca_formula from club_settings)
         when 'esquelico' then round((m.height_cm - m.sitting_height_cm) / m.sitting_height_cm * 100, 1)
         when 'perna_altura' then round(m.leg_eff / m.height_cm, 2)
         else m.alavanca_manual end as alavanca
from m;
revoke all on public.v_body_measurements from anon;

create or replace function public.import_history_rows(p_kind text, p_rows jsonb)
returns table (row_no int, status text, athlete_id uuid, group_id uuid, messages text[], clean jsonb)
language plpgsql stable security definer set search_path = public as $$
declare
  r jsonb; i int := 0; c record; msgs text[]; cl jsonb; v text; aid uuid; gid uuid; seg public.segment;
  tid uuid; new_tests jsonb := '{}'::jsonb; unit public.test_unit; num numeric;
begin
  if p_kind not in ('attendance', 'race_results', 'test_results', 'assessments') then
    raise exception 'Tipo de importação desconhecido: %', p_kind;
  end if;
  for r in select * from jsonb_array_elements(coalesce(p_rows, '[]'::jsonb)) loop
    i := i + 1; msgs := '{}'; cl := '{}'::jsonb; aid := null; gid := null;
    for c in select * from import_columns(p_kind) loop
      v := nullif(trim(coalesce(r ->> c.key, '')), '');
      begin
        if v is null then
          if c.required then msgs := msgs || ('Em falta: ' || c.header_pt); end if;
        elsif c.type = 'date' then cl := cl || jsonb_build_object(c.key, parse_pt_date(v));
        elsif c.type = 'time' then cl := cl || jsonb_build_object(c.key, parse_test_value(v, 'time'));
        elsif c.type = 'int' then
          if v !~ '^\d+$' then raise exception 'Valor inválido: %', v; end if;
          cl := cl || jsonb_build_object(c.key, v::int);
        else cl := cl || jsonb_build_object(c.key, v); end if;
      exception when others then msgs := msgs || sqlerrm;
      end;
    end loop;
    aid := import_find_athlete(cl->>'ftp_licence', cl->>'first_name', cl->>'last_name', (cl->>'date_of_birth')::date);
    if aid is null then msgs := array['Atleta não encontrado'] || msgs; end if;
    if p_kind = 'race_results' and cl->>'event_name' is null then msgs := array['Prova em falta'] || array_remove(msgs, 'Em falta: Prova'); end if;

    if cl ? 'segment' then
      seg := map_segment(cl->>'segment');
      if seg is null then msgs := msgs || ('Segmento desconhecido: ' || (cl->>'segment'));
      else cl := cl || jsonb_build_object('segment', seg); end if;
    end if;

    if p_kind = 'assessments' and cl ? 'score' then
      if (cl->>'score')::int not between 1 and 5 then msgs := msgs || ('Avaliação inválida (1–5): ' || (cl->>'score')); end if;
      if seg is not null and seg = 'outro' then msgs := msgs || 'Segmento inválido para avaliação: outro'::text; end if;
    end if;

    if p_kind = 'attendance' then
      if cl ? 'status' then
        v := case when norm_name(cl->>'status') like 'pres%' then 'present'
                  when norm_name(cl->>'status') like 'just%' or norm_name(cl->>'status') like 'exc%' then 'excused'
                  when norm_name(cl->>'status') like 'prov%' or norm_name(cl->>'status') like 'comp%' or norm_name(cl->>'status') = 'race' then 'race'
                  when norm_name(cl->>'status') like 'falt%' or norm_name(cl->>'status') like 'aus%' or norm_name(cl->>'status') like 'abs%' then 'absent' end;
        if v is null then msgs := msgs || ('Presença desconhecida: ' || (cl->>'status')); else cl := cl || jsonb_build_object('status', v); end if;
      end if;
      if cl ? 'group_name' then
        select g.id into gid from groups g where norm_name(g.name) = norm_name(cl->>'group_name');
        if gid is null then msgs := msgs || ('Grupo desconhecido: ' || (cl->>'group_name')); end if;
      elsif aid is not null then
        select a.group_id into gid from athletes a where a.id = aid;
      end if;
    end if;

    if p_kind = 'test_results' and cl ? 'test_name' then
      select t.id, t.unit into tid, unit from tests t where norm_name(t.name) = norm_name(cl->>'test_name') limit 1;
      if tid is null then
        unit := case
          when norm_name(cl->>'unit') in ('time', 'tempo') then 'time'
          when norm_name(cl->>'unit') in ('distance', 'distancia', 'm', 'metros') then 'distance'
          when norm_name(cl->>'unit') in ('reps', 'repeticoes') then 'reps'
          when norm_name(cl->>'unit') in ('points', 'pontos') then 'points' end::public.test_unit;
        if unit is null and new_tests ? norm_name(cl->>'test_name') then
          unit := (new_tests ->> norm_name(cl->>'test_name'))::public.test_unit;
        end if;
        if unit is null then
          msgs := msgs || ('Unidade em falta para teste novo: ' || (cl->>'test_name'));
        else
          new_tests := new_tests || jsonb_build_object(norm_name(cl->>'test_name'), unit);
          cl := cl || jsonb_build_object('unit', unit,
            'better', case when norm_name(cl->>'better') in ('higher', 'maior', 'mais alto') then 'higher'
                           when norm_name(cl->>'better') in ('lower', 'menor', 'mais baixo') then 'lower'
                           when unit = 'time' then 'lower' else 'higher' end);
        end if;
      end if;
      if unit is not null and cl ? 'value' then
        begin
          num := parse_test_value(cl->>'value', unit);
          cl := cl || jsonb_build_object('value_num', num);
        exception when others then msgs := msgs || sqlerrm;
        end;
      end if;
    end if;

    return query select i, case when array_length(msgs, 1) is null then 'novo' else 'erro' end,
      aid, gid, case when array_length(msgs, 1) is null then null else msgs end, cl;
  end loop;
end $$;

