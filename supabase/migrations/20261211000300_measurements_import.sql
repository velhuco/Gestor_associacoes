-- Units for jump/asymmetry tests, and the "Medições" (body measurements) sheet in import/export.

alter type public.test_unit add value if not exists 'cm';
alter type public.test_unit add value if not exists 'percent';

-- expose the typed-in alavanca too (export round-trip)
create or replace view public.v_body_measurements with (security_invoker = true) as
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
         else m.alavanca_manual end as alavanca,
       m.alavanca_manual
from m;


create or replace function public.import_columns(p_kind text)
returns table (key text, header_pt text, required boolean, type text, target text, sort int)
language sql immutable as $$
  with ref(key, header_pt, required, type, target, sort) as (values
    ('ftp_licence','Licença FTP',false,'text','ref',1), ('first_name','Nome',false,'text','ref',2),
    ('last_name','Apelido',false,'text','ref',3), ('date_of_birth','Data de nascimento',false,'date','ref',4))
  select * from (values
    ('first_name','Nome',false,'text','athletes',1), ('last_name','Apelido',false,'text','athletes',2),
    ('date_of_birth','Data de nascimento',false,'date','athletes',3), ('sex','Sexo',false,'text','athletes',4),
    ('group_name','Grupo',false,'text','meta',5), ('status','Estado',false,'text','athletes',6),
    ('phone','Contacto principal',false,'text','athletes',7), ('email','Email',false,'text','athlete_private',8),
    ('nif','NIF',false,'text','athlete_private',9), ('address','Morada',false,'text','athlete_private',10),
    ('postal_code','Código postal',false,'text','athlete_private',11), ('locality','Localidade',false,'text','athlete_private',12),
    ('join_date','Data de entrada',false,'date','athletes',13), ('membership_number','Número de sócio',false,'text','athletes',14),
    ('ftp_licence','Licença FTP',false,'text','athletes',15), ('licence_expiry','Validade da licença',false,'date','athletes',16),
    ('medical_exam_expiry','Validade do exame médico',false,'date','athletes',17), ('medical_notes','Notas médicas',false,'text','athlete_medical',18),
    ('emergency_name','Contacto de emergência',false,'text','athletes',19), ('emergency_phone','Telefone de emergência',false,'text','athletes',20),
    ('guardian_name','Encarregado de educação',false,'text','athletes',21), ('guardian_phone','Telefone do encarregado',false,'text','athletes',22),
    ('guardian_email','Email do encarregado',false,'text','athlete_private',23), ('guardian_relationship','Parentesco',false,'text','athletes',24),
    ('consent_date','Data do consentimento',false,'date','athletes',25), ('image_consent','Consentimento de imagem',false,'bool','athletes',26),
    ('consent_by','Consentimento dado por',false,'text','athletes',27), ('level_swim','Nível natação',false,'text','athletes',28),
    ('level_bike','Nível ciclismo',false,'text','athletes',29), ('level_run','Nível corrida',false,'text','athletes',30),
    ('equipment_notes','Equipamento',false,'text','athletes',31), ('notes','Notas',false,'text','athletes',32),
    ('exception_kind','Exceção',false,'text','meta',33), ('exception_reason','Motivo da exceção',false,'text','meta',34),
    ('full_name','Nome completo',false,'text','meta',35), ('is_member','Sócio',false,'bool','athletes',36),
    ('in_school','Escola',false,'bool','athletes',37), ('parish','Freguesia',false,'text','athlete_private',38),
    ('municipality','Concelho',false,'text','athlete_private',39), ('district','Distrito',false,'text','athlete_private',40)
  ) v(key, header_pt, required, type, target, sort) where p_kind = 'athletes'
  union all select * from ref where p_kind in ('attendance', 'race_results', 'test_results', 'assessments', 'body_measurements')
  union all select * from (values
    ('session_date','Data do treino',true,'date','row',10), ('group_name','Grupo',false,'text','row',11),
    ('segment','Segmento',false,'text','row',12), ('status','Presença',true,'text','row',13)
  ) v(key, header_pt, required, type, target, sort) where p_kind = 'attendance'
  union all select * from (values
    ('date','Data',true,'date','row',10), ('event_name','Prova',true,'text','row',11), ('distance','Distância',false,'text','row',12),
    ('category','Escalão',false,'text','row',13), ('overall_time','Tempo final',false,'time','row',14), ('swim','Natação',false,'time','row',15),
    ('t1','T1',false,'time','row',16), ('bike','Ciclismo',false,'time','row',17), ('t2','T2',false,'time','row',18), ('run','Corrida',false,'time','row',19),
    ('position_overall','Classificação geral',false,'int','row',20), ('position_category','Classificação no escalão',false,'int','row',21),
    ('notes','Notas',false,'text','row',22)
  ) v(key, header_pt, required, type, target, sort) where p_kind = 'race_results'
  union all select * from (values
    ('test_name','Teste',true,'text','row',10), ('segment','Segmento',false,'text','row',11), ('unit','Unidade',false,'text','row',12),
    ('better','Melhor',false,'text','row',13), ('date','Data',true,'date','row',14), ('value','Resultado',true,'text','row',15),
    ('notes','Notas',false,'text','row',16)
  ) v(key, header_pt, required, type, target, sort) where p_kind = 'test_results'
  union all select * from (values
    ('date','Data',true,'date','row',10), ('segment','Segmento',true,'text','row',11), ('score','Avaliação',true,'int','row',12),
    ('comment','Comentário',false,'text','row',13)
  ) v(key, header_pt, required, type, target, sort) where p_kind = 'assessments'
  union all select * from (values
    ('date','Data',true,'date','row',5), ('weight_kg','Peso (kg)',false,'num','row',6), ('height_cm','Altura (cm)',false,'num','row',7),
    ('leg_length_cm','Comprimento da perna (cm)',false,'num','row',8), ('sitting_height_cm','Altura sentado 90º (cm)',false,'num','row',9),
    ('alavanca_manual','Alavanca (manual)',false,'num','row',10), ('notes','Notas',false,'text','row',11)
  ) v(key, header_pt, required, type, target, sort) where p_kind = 'body_measurements'
$$;

create or replace function public.import_history_rows(p_kind text, p_rows jsonb)
returns table (row_no int, status text, athlete_id uuid, group_id uuid, messages text[], clean jsonb)
language plpgsql stable security definer set search_path = public as $$
declare
  r jsonb; i int := 0; c record; msgs text[]; cl jsonb; v text; aid uuid; gid uuid; seg public.segment;
  tid uuid; new_tests jsonb := '{}'::jsonb; unit public.test_unit; num numeric;
begin
  if p_kind not in ('attendance', 'race_results', 'test_results', 'assessments', 'body_measurements') then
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
        elsif c.type = 'num' then
          v := replace(v, ',', '.');
          if v !~ '^\d+(\.\d+)?$' then raise exception 'Valor inválido: %', r ->> c.key; end if;
          cl := cl || jsonb_build_object(c.key, v::numeric);
        elsif c.type = 'int' then
          if v !~ '^\d+$' then raise exception 'Valor inválido: %', v; end if;
          cl := cl || jsonb_build_object(c.key, v::int);
        else cl := cl || jsonb_build_object(c.key, v); end if;
      exception when others then msgs := msgs || sqlerrm;
      end;
    end loop;
    aid := import_find_athlete(cl->>'ftp_licence', cl->>'first_name', cl->>'last_name', (cl->>'date_of_birth')::date);
    if aid is null then msgs := array['Atleta não encontrado'] || msgs; end if;
    if p_kind = 'body_measurements' and not (cl ?| array['weight_kg', 'height_cm', 'leg_length_cm', 'sitting_height_cm', 'alavanca_manual'])
       and not exists (select 1 from unnest(msgs) m where m like 'Valor inválido%') then
      msgs := msgs || 'Sem medições'::text;
    end if;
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
          when norm_name(cl->>'unit') in ('points', 'pontos') then 'points'
          when norm_name(cl->>'unit') in ('cm', 'centimetros') then 'cm'
          when norm_name(cl->>'unit') in ('%', 'percent', 'percentagem') then 'percent' end::public.test_unit;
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

create or replace function public.import_commit_history(p_kind text, p_rows jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare rs jsonb; e jsonb; cl jsonb; errs int; n int := 0; created int := 0; tid uuid; sid uuid;
begin
  select coalesce(jsonb_agg(to_jsonb(h) order by h.row_no), '[]'::jsonb) into rs from import_history_rows(p_kind, p_rows) h;
  select count(*) into errs from jsonb_array_elements(rs) x where x->>'status' = 'erro';
  if errs > 0 then raise exception 'Importação recusada: % linhas com erro', errs; end if;
  for e in select * from jsonb_array_elements(rs) loop
    cl := e->'clean';
    if p_kind = 'test_results' then
      select id into tid from tests where norm_name(name) = norm_name(cl->>'test_name') limit 1;
      if tid is null then
        insert into tests (name, segment, unit, better)
        values (cl->>'test_name', coalesce((cl->>'segment')::public.segment, 'outro'), (cl->>'unit')::public.test_unit, (cl->>'better')::public.better_dir)
        returning id into tid;
        created := created + 1;
      end if;
      insert into test_results (test_id, athlete_id, date, value, notes)
      values (tid, (e->>'athlete_id')::uuid, (cl->>'date')::date, (cl->>'value_num')::numeric, cl->>'notes');
    elsif p_kind = 'race_results' then
      insert into race_results (athlete_id, date, event_name, distance, category, overall_seconds, swim_seconds, t1_seconds,
                                bike_seconds, t2_seconds, run_seconds, position_overall, position_category, notes)
      values ((e->>'athlete_id')::uuid, (cl->>'date')::date, cl->>'event_name', cl->>'distance', cl->>'category',
              (cl->>'overall_time')::numeric, (cl->>'swim')::numeric, (cl->>'t1')::numeric, (cl->>'bike')::numeric,
              (cl->>'t2')::numeric, (cl->>'run')::numeric, (cl->>'position_overall')::int, (cl->>'position_category')::int, cl->>'notes');
    elsif p_kind = 'assessments' then
      insert into assessments (athlete_id, date, segment, score, comment)
      values ((e->>'athlete_id')::uuid, (cl->>'date')::date, (cl->>'segment')::public.segment, (cl->>'score')::int, cl->>'comment');
    elsif p_kind = 'body_measurements' then
      insert into body_measurements (athlete_id, date, weight_kg, height_cm, leg_length_cm, sitting_height_cm, alavanca_manual, notes)
      values ((e->>'athlete_id')::uuid, (cl->>'date')::date, (cl->>'weight_kg')::numeric, (cl->>'height_cm')::numeric,
              (cl->>'leg_length_cm')::numeric, (cl->>'sitting_height_cm')::numeric, (cl->>'alavanca_manual')::numeric, cl->>'notes')
      on conflict (athlete_id, date) do update set
        weight_kg = coalesce(excluded.weight_kg, body_measurements.weight_kg),
        height_cm = coalesce(excluded.height_cm, body_measurements.height_cm),
        leg_length_cm = coalesce(excluded.leg_length_cm, body_measurements.leg_length_cm),
        sitting_height_cm = coalesce(excluded.sitting_height_cm, body_measurements.sitting_height_cm),
        alavanca_manual = coalesce(excluded.alavanca_manual, body_measurements.alavanca_manual),
        notes = coalesce(excluded.notes, body_measurements.notes);
    elsif p_kind = 'attendance' then
      select s.id into sid from sessions s
       where s.group_id = (e->>'group_id')::uuid and s.starts_at::date = (cl->>'session_date')::date
         and s.segment is not distinct from (cl->>'segment')::public.segment
       limit 1;
      if sid is null then
        insert into sessions (group_id, starts_at, segment)
        values ((e->>'group_id')::uuid, ((cl->>'session_date')::date + time '12:00') at time zone 'Europe/Lisbon', (cl->>'segment')::public.segment)
        returning id into sid;
        created := created + 1;
      end if;
      insert into attendance (session_id, athlete_id, status)
      values (sid, (e->>'athlete_id')::uuid, (cl->>'status')::public.attendance_status)
      on conflict (session_id, athlete_id) do update set status = excluded.status;
    end if;
    n := n + 1;
  end loop;
  perform log_event('import', jsonb_build_object('kind', p_kind, 'inserted', n, 'created', created));
  return jsonb_build_object('inserted', n) || case
    when p_kind = 'test_results' then jsonb_build_object('tests_created', created)
    when p_kind = 'attendance' then jsonb_build_object('sessions_created', created)
    else '{}'::jsonb end;
end $$;

revoke execute on function public.import_history_rows(text, jsonb), public.import_commit_history(text, jsonb)
  from anon, public, authenticated;
