-- Import: shared column definitions, Portuguese date parsing, dry-run preview and all-or-nothing commit.
-- The web panel parses the file and sends rows keyed by import_columns() keys (string values).

create or replace function public.parse_pt_date(p text) returns date
language plpgsql stable as $$
declare s text := trim(coalesce(p, '')); d date;
begin
  if s = '' then return null; end if;
  begin
    if s ~ '^\d{1,2}[/-]\d{1,2}[/-]\d{4}$' then
      d := to_date(regexp_replace(s, '-', '/', 'g'), 'DD/MM/YYYY');
      if to_char(d, 'FMDD/FMMM/YYYY') <> regexp_replace(regexp_replace(s, '-', '/', 'g'), '(^|/)0', '\1', 'g') then
        raise exception 'bad';
      end if;
      return d;
    elsif s ~ '^\d{4}-\d{2}-\d{2}$' then
      return s::date;
    elsif s ~ '^\d{1,6}(\.0+)?$' then
      return date '1899-12-30' + floor(s::numeric)::int;
    end if;
  exception when others then null;
  end;
  raise exception 'Data inválida: %', p;
end $$;

create or replace function public.norm_name(p text) returns text
language sql immutable as $$ select lower(extensions.unaccent(regexp_replace(trim(coalesce(p, '')), '\s+', ' ', 'g'))) $$;

-- Single source of column definitions for the import template and the Excel export.
create or replace function public.import_columns(p_kind text)
returns table (key text, header_pt text, required boolean, type text, target text, sort int)
language sql immutable as $$
  select * from (values
    ('first_name','Nome',true,'text','athletes',1), ('last_name','Apelido',true,'text','athletes',2),
    ('date_of_birth','Data de nascimento',false,'date','athletes',3), ('sex','Sexo',false,'text','athletes',4),
    ('group_name','Grupo',false,'text','meta',5), ('status','Estado',false,'text','athletes',6),
    ('phone','Telefone',false,'text','athletes',7), ('email','Email',false,'text','athlete_private',8),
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
    ('exception_kind','Exceção',false,'text','meta',33), ('exception_reason','Motivo da exceção',false,'text','meta',34)
  ) v(key, header_pt, required, type, target, sort)
  where p_kind = 'athletes'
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
  if p_key = 'sex' then return upper(left(s, 1)); end if;
  if p_key = 'status' then
    return case lower(left(s, 3)) when 'ina' then 'inactive' when 'les' then 'injured' when 'inj' then 'injured' else 'active' end;
  end if;
  if p_key = 'consent_by' then
    return case when lower(s) like 'enc%' or lower(s) = 'guardian' then 'guardian' else 'self' end;
  end if;
  return s;
end $$;

create or replace function public.import_find_athlete(p_licence text, p_first text, p_last text, p_dob date) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select id from athletes where nullif(trim(p_licence), '') is not null and ftp_licence = trim(p_licence) limit 1),
    (select id from athletes where p_dob is not null and date_of_birth = p_dob
       and norm_name(first_name) = norm_name(p_first) and norm_name(last_name) = norm_name(p_last) limit 1))
$$;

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
    if coalesce(cl->>'first_name', '') = '' or coalesce(cl->>'last_name', '') = '' then msgs := msgs || 'Nome em falta'::text; end if;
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
      if gname is not null then
        select id into gid from groups where norm_name(name) = norm_name(gname);
        if gid is null then msgs := msgs || ('Grupo desconhecido: ' || gname); end if;
      elsif aid is not null then
        select a.group_id into gid from athletes a where a.id = aid;
      elsif group_mode() = 'open' then
        select default_group_id into gid from club_settings;
      elsif dob is not null then
        gid := group_for_age(age_in_season(dob, ref_year));
      end if;
      if gid is null and array_length(msgs, 1) is null then msgs := msgs || 'Sem grupo: indicar Grupo ou data de nascimento'::text; end if;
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

create or replace function public.import_preview(p_kind text, p_rows jsonb, p_group_list jsonb default null)
returns table (row_no int, status text, athlete_id uuid, group_id uuid, messages text[])
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  if p_kind = 'athletes' then
    return query select c.row_no, c.status, c.athlete_id, c.group_id, c.messages from import_classify_athletes(p_rows, p_group_list) c;
  else
    return query select * from import_classify_history(p_kind, p_rows);
  end if;
end $$;

create or replace function public.import_write(p_table text, p_cols text[], p_data jsonb, p_id uuid, p_insert boolean) returns uuid
language plpgsql security definer set search_path = public as $$
declare cols text; id_col text := case when p_table = 'athletes' then 'id' else 'athlete_id' end; new_id uuid;
begin
  if array_length(p_cols, 1) is null then return p_id; end if;
  cols := (select string_agg(quote_ident(x), ',') from unnest(p_cols) x);
  if p_insert then
    execute format('insert into %I (%s) select %s from jsonb_populate_record(null::%I, $1) returning %I', p_table, cols, cols, p_table, id_col)
      into new_id using p_data;
    return new_id;
  end if;
  execute format('update %I set (%s) = (select %s from jsonb_populate_record(null::%I, $1)) where %I = $2', p_table, cols, cols, p_table, id_col)
    using p_data, p_id;
  return p_id;
end $$;

create or replace function public.import_commit(p_kind text, p_rows jsonb, p_group_list jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c record; errs int; ins int := 0; upd int := 0; aid uuid; d jsonb; tcols text[]; rs jsonb;
begin
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  if p_kind <> 'athletes' then return import_commit_history(p_kind, p_rows); end if;
  select coalesce(jsonb_agg(to_jsonb(x) order by x.row_no), '[]'::jsonb) into rs from import_classify_athletes(p_rows, p_group_list) x;
  select count(*) into errs from jsonb_array_elements(rs) e where e->>'status' = 'erro';
  if errs > 0 then raise exception 'Importação recusada: % linhas com erro', errs; end if;
  for c in select (e->>'row_no')::int as row_no, (e->>'athlete_id')::uuid as athlete_id, (e->>'group_id')::uuid as group_id,
                  e->'clean' as clean, nullif(e->'exc', 'null'::jsonb) as exc
           from jsonb_array_elements(rs) e loop
    d := c.clean || jsonb_build_object('group_id', c.group_id);
    tcols := array(select key from import_columns('athletes') where target = 'athletes' and d ? key) || 'group_id'::text;
    if c.athlete_id is null then
      aid := import_write('athletes', tcols, d, null, true); ins := ins + 1;
    else
      aid := import_write('athletes', tcols, d, c.athlete_id, false); upd := upd + 1;
    end if;
    tcols := array(select key from import_columns('athletes') where target = 'athlete_private' and d ? key);
    if array_length(tcols, 1) is not null then
      insert into athlete_private (athlete_id) values (aid) on conflict do nothing;
      perform import_write('athlete_private', tcols, d || jsonb_build_object('athlete_id', aid), aid, false);
    end if;
    tcols := array(select key from import_columns('athletes') where target = 'athlete_medical' and d ? key);
    if array_length(tcols, 1) is not null then
      insert into athlete_medical (athlete_id) values (aid) on conflict do nothing;
      perform import_write('athlete_medical', tcols, d || jsonb_build_object('athlete_id', aid), aid, false);
    end if;
    if c.exc is not null then
      update group_exceptions set active = false where athlete_id = aid and active;
      insert into group_exceptions (athlete_id, kind, target_group_id, reason)
      values (aid, c.exc->>'kind', case when c.exc->>'kind' = 'place' then c.group_id end, c.exc->>'reason');
    end if;
  end loop;
  perform log_event('import', jsonb_build_object('kind', p_kind, 'inserted', ins, 'updated', upd));
  return jsonb_build_object('inserted', ins, 'updated', upd);
end $$;

-- history kinds are added in the next migration; placeholders keep the dispatch compiling.
create or replace function public.import_classify_history(p_kind text, p_rows jsonb)
returns table (row_no int, status text, athlete_id uuid, group_id uuid, messages text[])
language plpgsql as $$ begin raise exception 'Tipo de importação desconhecido: %', p_kind; end $$;
create or replace function public.import_commit_history(p_kind text, p_rows jsonb) returns jsonb
language plpgsql as $$ begin raise exception 'Tipo de importação desconhecido: %', p_kind; end $$;

revoke execute on function public.import_preview(text, jsonb, jsonb), public.import_commit(text, jsonb, jsonb),
  public.import_write(text, text[], jsonb, uuid, boolean), public.import_classify_athletes(jsonb, jsonb),
  public.import_find_athlete(text, text, text, date) from anon, public;
revoke execute on function public.import_write(text, text[], jsonb, uuid, boolean), public.import_classify_athletes(jsonb, jsonb),
  public.import_find_athlete(text, text, text, date) from authenticated;
grant execute on function public.import_preview(text, jsonb, jsonb), public.import_commit(text, jsonb, jsonb) to authenticated;
