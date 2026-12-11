-- Security advisor fixes.
-- 1. SECURITY DEFINER functions were still executable by anon through the default PUBLIC grant
--    (e.g. /rest/v1/rpc/log_event let anyone write audit entries). Keep every role's current
--    effective access except anon's: make PUBLIC's grant explicit for authenticated/service_role
--    where they had it, then revoke PUBLIC and anon.
-- 2. Pin search_path on the remaining plain functions.
-- 3. New functions in public are no longer executable by anon/PUBLIC by default.

do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig, p.prosecdef
             from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prokind = 'f'
              and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e') loop
    if f.prosecdef then
      if has_function_privilege('authenticated', f.sig, 'execute') then
        execute format('grant execute on function %s to authenticated', f.sig);
      end if;
      if has_function_privilege('service_role', f.sig, 'execute') then
        execute format('grant execute on function %s to service_role', f.sig);
      end if;
      execute format('revoke execute on function %s from public, anon', f.sig);
    end if;
  end loop;
end $$;

alter function public.club_settings_guard() set search_path = public;
alter function public.age_in_season(date, int) set search_path = public;
alter function public.parse_test_value(text, public.test_unit) set search_path = public;
alter function public.parse_pt_date(text) set search_path = public;
alter function public.norm_name(text) set search_path = public;
alter function public.import_columns(text) set search_path = public;
alter function public.import_value(text, text, text) set search_path = public;
alter function public.import_header_aliases() set search_path = public;
alter function public.map_segment(text) set search_path = public;
alter function public.bmi_category_who(numeric) set search_path = public;
alter function public.maturity_offset(text, numeric, numeric, numeric) set search_path = public;

alter default privileges in schema public revoke execute on functions from public, anon;
