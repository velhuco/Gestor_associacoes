-- Privacy fixes found while building the web athlete record (W4/W5):
-- 1. an admin reading medical notes is logged by the database itself, not only by the panel;
-- 2. anonymising an athlete also removes their personal data from earlier change-log rows.

create or replace function public.get_medical_notes(p_athlete uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v_group uuid; v_notes text;
begin
  if not is_staff() then raise exception 'Sem acesso'; end if;
  select group_id into v_group from athletes where id = p_athlete;
  if v_group is null and not is_admin() then return null; end if;
  if is_admin() or not is_own_group(v_group) then
    perform log_event('medical_read', jsonb_build_object('athlete_id', p_athlete));
  end if;
  select medical_notes into v_notes from athlete_medical where athlete_id = p_athlete;
  return v_notes;
end $$;

create or replace function public.anonymise_athlete(p_athlete uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  update athletes set
    first_name = 'Anonimizado', last_name = left(id::text, 8),
    date_of_birth = make_date(extract(year from date_of_birth)::int, 1, 1),
    sex = null, photo_path = null, phone = null, join_date = null, membership_number = null,
    ftp_licence = null, licence_expiry = null, medical_exam_expiry = null,
    emergency_name = null, emergency_phone = null, guardian_name = null, guardian_phone = null,
    guardian_relationship = null, consent_date = null, image_consent = null, consent_by = null,
    level_swim = null, level_bike = null, level_run = null, equipment_notes = null, notes = null,
    status = 'inactive'
  where id = p_athlete;
  delete from athlete_private where athlete_id = p_athlete;
  delete from athlete_medical where athlete_id = p_athlete;
  update assessments set comment = null where athlete_id = p_athlete;
  -- Earlier log rows keep who did what and when; their copied values go.
  update audit_log set details = jsonb_build_object('athlete_id', p_athlete, 'redacted', true)
  where row_id = p_athlete
     or details->>'athlete_id' = p_athlete::text
     or details->'old'->>'athlete_id' = p_athlete::text
     or details->'new'->>'athlete_id' = p_athlete::text;
  perform log_event('anonymise', jsonb_build_object('athlete_id', p_athlete));
end $$;
