-- Replace the groups' age rules in one transaction (web panel, Definições do clube).
-- Row-by-row writes from the client could leave the table half-updated when two ranges briefly overlap
-- (the exclusion constraint on group_age_rules), so the panel saves all rules through this function.

create or replace function public.set_age_rules(p_rules jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare r jsonb; n int := 0; lo int; hi int;
begin
  if not is_admin() then raise exception 'Apenas o administrador'; end if;
  if jsonb_typeof(coalesce(p_rules, '[]')) <> 'array' then raise exception 'Regras inválidas'; end if;
  delete from group_age_rules where true;
  for r in select * from jsonb_array_elements(coalesce(p_rules, '[]')) loop
    lo := (r->>'min')::int;
    hi := (r->>'max')::int;
    if lo is null or hi is null or lo < 0 or hi < lo then
      raise exception 'Idades inválidas: a idade máxima tem de ser igual ou maior que a mínima';
    end if;
    insert into group_age_rules (group_id, ages) values ((r->>'group_id')::uuid, int4range(lo, hi + 1));
    n := n + 1;
  end loop;
  perform log_event('age_rules', jsonb_build_object('rules', coalesce(p_rules, '[]')));
  return n;
end $$;

revoke execute on function public.set_age_rules(jsonb) from public, anon;
grant execute on function public.set_age_rules(jsonb) to authenticated;
