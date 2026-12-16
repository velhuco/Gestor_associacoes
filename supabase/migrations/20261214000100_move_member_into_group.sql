-- Moving someone into a training group puts them in the school. Before, moving a member-only
-- athlete did nothing: the trigger clears the group of anyone outside the school.
create or replace function public.move_athlete(p_athlete uuid, p_group uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  update athletes set group_id = p_group, in_school = true where id = p_athlete;
  perform log_event('move', jsonb_build_object('athlete_id', p_athlete, 'group_id', p_group, 'reason', p_reason));
end $$;
