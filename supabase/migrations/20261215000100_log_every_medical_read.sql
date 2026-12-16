-- Coaches can now use the web panel too. Every read of medical notes is logged, whoever reads them and in any
-- group mode (before, a coach reading their own group, or any group in open mode, was not logged).
create or replace function public.get_medical_notes(p_athlete uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v_group uuid; v_notes text;
begin
  if not is_staff() then raise exception 'Sem acesso'; end if;
  select group_id into v_group from athletes where id = p_athlete;
  if v_group is null and not is_admin() then return null; end if;
  perform log_event('medical_read', jsonb_build_object('athlete_id', p_athlete));
  select medical_notes into v_notes from athlete_medical where athlete_id = p_athlete;
  return v_notes;
end $$;
