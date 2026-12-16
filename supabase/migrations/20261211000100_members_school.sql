-- Sócios (club members, often adults) and school athletes in one person record.
-- A group is required only for school athletes. Import: full name split, school derived from age,
-- postcode normalised, header aliases for typical club files.

alter table public.athletes
  add column in_school boolean not null default true,
  add column is_member boolean not null default false,
  alter column group_id drop not null,
  add constraint athletes_school_needs_group check (not in_school or group_id is not null);
comment on column public.athletes.in_school is 'Atleta da escola (treina num grupo)';
comment on column public.athletes.is_member is 'Sócio do clube';
comment on column public.athletes.phone is 'Contacto principal: do atleta e/ou do encarregado';

alter table public.athlete_private
  add column parish text, add column municipality text, add column district text;

create or replace function public.athletes_before_write() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not new.in_school then
    new.group_id := null;
  elsif new.group_id is null and group_mode() = 'open' then
    new.group_id := (select default_group_id from club_settings);
  end if;
  if tg_op = 'UPDATE' then
    if new.group_id is distinct from old.group_id and group_mode() = 'by_group' and not is_admin() then
      raise exception 'Só o administrador pode mudar o grupo';
    end if;
    new.updated_at := now();
    new.updated_by := auth.uid();
  end if;
  return new;
end $$;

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
  union all select * from ref where p_kind in ('attendance', 'race_results', 'test_results', 'assessments')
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
$$;

-- Header aliases (lower-case, accents removed) used by the web import to map a club's own file.
create or replace function public.import_header_aliases()
returns table (kind text, key text, alias text)
language sql immutable as $$
  values
    ('athletes','full_name','nome'), ('athletes','full_name','nome completo'), ('athletes','full_name','nome_completo'),
    ('athletes','date_of_birth','data_nascimento'), ('athletes','date_of_birth','data nascimento'), ('athletes','date_of_birth','nascimento'),
    ('athletes','sex','sexo'), ('athletes','sex','genero'),
    ('athletes','phone','telemovel'), ('athletes','phone','telefone'), ('athletes','phone','contacto'),
    ('athletes','address','morada'), ('athletes','postal_code','codigo_postal'), ('athletes','postal_code','cod postal'),
    ('athletes','locality','localidade'), ('athletes','municipality','ctt_concelho'), ('athletes','municipality','concelho'),
    ('athletes','district','ctt_distrito'), ('athletes','district','distrito'),
    ('athletes','parish','ctt_freguesia'), ('athletes','parish','freguesia'),
    ('athletes','membership_number','numero_socio'), ('athletes','membership_number','n socio'),
    ('athletes','is_member','socio'), ('athletes','in_school','escola'), ('athletes','email','e-mail'),
    ('athletes','nif','contribuinte')
$$;

create or replace function public.import_value(p_value text, p_type text, p_key text) returns text
language plpgsql stable as $$
declare s text := trim(coalesce(p_value, ''));
begin
  if s = '' then return null; end if;
  if p_type = 'date' then return parse_pt_date(s)::text; end if;
  if p_type = 'bool' then
    if lower(s) in ('sim','s','true','1','x','yes') then return 'true'; end if;
    if lower(s) in ('não','nao','n','false','0','no') then return 'false'; end if;
    raise exception 'Valor inválido em %: %', p_key, p_value;
  end if;
  if p_key = 'postal_code' then
    s := regexp_replace(s, '\s', '', 'g');
    if s ~ '^\d{7}$' then return left(s, 4) || '-' || right(s, 3); end if;
    if s ~ '^\d{4}-\d{3}$' or s ~ '^\d{4}$' then return s; end if;
    raise exception 'Código postal inválido: %', p_value;
  end if;
  if p_key = 'sex' then return upper(left(s, 1)); end if;
  if p_key = 'status' then
    return case lower(left(s, 3)) when 'ina' then 'inactive' when 'les' then 'injured' when 'inj' then 'injured' else 'active' end;
  end if;
  if p_key = 'consent_by' then
    return case when lower(s) like 'enc%' or lower(s) = 'guardian' then 'guardian' else 'self' end;
  end if;
  return s;
end $$;

create or replace function public.import_classify_athletes(p_rows jsonb, p_group_list jsonb)
returns table (row_no int, status text, athlete_id uuid, group_id uuid, messages text[], clean jsonb, exc jsonb)
language plpgsql stable security definer set search_path = public as $$
declare
  r jsonb; i int := 0; c record; msgs text[]; cl jsonb; v text; dob date; k text; seen jsonb := '{}'::jsonb;
  aid uuid; gid uuid; gname text; gl jsonb; ref_year int; ex jsonb;
begin
  select reference_year into ref_year from seasons order by change_date desc limit 1;
  ref_year := coalesce(ref_year, extract(year from current_date)::int);
  for r in select * from jsonb_array_elements(coalesce(p_rows, '[]')) loop
    i := i + 1; msgs := '{}'; cl := '{}'; dob := null; aid := null; gid := null; ex := null;
    for c in select * from import_columns('athletes') loop
      begin
        v := import_value(r ->> c.key, c.type, c.key);
        if v is not null then cl := cl || jsonb_build_object(c.key, v); end if;
      exception when others then msgs := msgs || sqlerrm;
      end;
    end loop;
    -- "Nome completo": first word = first name, the rest = surname(s)
    if coalesce(cl->>'first_name', '') = '' and coalesce(cl->>'full_name', '') <> '' then
      v := regexp_replace(trim(cl->>'full_name'), '\s+', ' ', 'g');
      if position(' ' in v) > 0 then
        cl := cl || jsonb_build_object('first_name', split_part(v, ' ', 1), 'last_name', substr(v, position(' ' in v) + 1));
      end if;
    end if;
    if coalesce(cl->>'first_name', '') = '' or coalesce(cl->>'last_name', '') = '' then msgs := msgs || 'Nome em falta (nome e apelido)'::text; end if;
    dob := (cl->>'date_of_birth')::date;
    if array_length(msgs, 1) is null then
      k := coalesce('L:' || (cl->>'ftp_licence'), 'N:' || norm_name(cl->>'first_name') || '|' || norm_name(cl->>'last_name') || '|' || coalesce(dob::text, ''));
      if seen ? k then
        msgs := msgs || format('Duplicado no ficheiro (linha %s)', seen->>k);
      else
        seen := seen || jsonb_build_object(k, i);
      end if;
    end if;
    if array_length(msgs, 1) is null then
      aid := import_find_athlete(cl->>'ftp_licence', cl->>'first_name', cl->>'last_name', dob);
      select g into gl from jsonb_array_elements(coalesce(p_group_list, '[]')) g
        where (nullif(g->>'ftp_licence', '') is not null and g->>'ftp_licence' = cl->>'ftp_licence')
           or (norm_name(g->>'first_name') = norm_name(cl->>'first_name') and norm_name(g->>'last_name') = norm_name(cl->>'last_name')
               and parse_pt_date(g->>'date_of_birth') is not distinct from dob)
        limit 1;
      gname := coalesce(cl->>'group_name', gl->>'group_name');
      -- Escola: explicit, else kept for known people, else derived from age (under 18, or matching a group's age range)
      if cl->>'in_school' is null then
        if aid is not null then
          cl := cl || jsonb_build_object('in_school', (select a.in_school from athletes a where a.id = aid)::text);
        elsif gname is not null or dob is null or age_in_season(dob, ref_year) < 18
              or group_for_age(age_in_season(dob, ref_year)) is not null then
          cl := cl || jsonb_build_object('in_school', 'true');
        else
          cl := cl || jsonb_build_object('in_school', 'false');
        end if;
      end if;
      if cl->>'in_school' = 'false' and cl->>'is_member' is null and aid is null then
        cl := cl || jsonb_build_object('is_member', 'true');
      end if;
      if cl->>'in_school' = 'false' then
        gid := null;
      elsif gname is not null then
        select id into gid from groups where norm_name(name) = norm_name(gname);
        if gid is null then msgs := msgs || ('Grupo desconhecido: ' || gname); end if;
      elsif aid is not null then
        select a.group_id into gid from athletes a where a.id = aid;
      else
        if dob is not null then gid := group_for_age(age_in_season(dob, ref_year)); end if;
        if gid is null and group_mode() = 'open' then select default_group_id into gid from club_settings; end if;
      end if;
      if gid is null and cl->>'in_school' = 'true' and array_length(msgs, 1) is null then msgs := msgs || 'Sem grupo: indicar Grupo ou data de nascimento'::text; end if;
      if coalesce(cl->>'exception_kind', gl->>'exception_kind') is not null then
        ex := jsonb_build_object('kind', case when lower(coalesce(cl->>'exception_kind', gl->>'exception_kind')) like 'col%' or lower(coalesce(cl->>'exception_kind', gl->>'exception_kind')) = 'place' then 'place' else 'keep' end,
                                 'reason', coalesce(cl->>'exception_reason', gl->>'exception_reason', 'importado'));
      end if;
    end if;
    return query select i,
      case when array_length(msgs, 1) is not null then 'erro' when aid is not null then 'atualizar' else 'novo' end,
      aid, gid, case when array_length(msgs, 1) is null then null else msgs end, cl, ex;
  end loop;
end $$;

create or replace function public.season_change_preview(p_season uuid)
returns table (athlete_id uuid, athlete_name text, current_group_id uuid, proposed_group_id uuid,
               age int, kind text, exception_id uuid, exception_reason text)
language plpgsql stable security definer set search_path = public as $$
declare v_year int;
begin
  if group_mode() = 'open' then raise exception 'Mudança de época desativada (modo aberto)'; end if;
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  select reference_year into v_year from seasons where id = p_season;
  return query
  with x as (
    select a.id, a.first_name || ' ' || a.last_name as nm, a.group_id as cur,
           age_in_season(a.date_of_birth, v_year) as ag,
           group_for_age(age_in_season(a.date_of_birth, v_year)) as rg,
           e.id as eid, e.reason as er
    from athletes a
    left join group_exceptions e on e.athlete_id = a.id and e.active
    where a.status in ('active', 'injured') and a.in_school
  )
  select x.id, x.nm, x.cur, x.rg, x.ag,
         case when x.rg is null then 'no_rule'
              when x.eid is not null then 'exception'
              else 'move' end,
         x.eid, x.er
  from x
  where x.rg is null or x.rg <> x.cur;
end $$;
