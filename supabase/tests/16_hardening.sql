-- Security advisor findings: nothing SECURITY DEFINER callable without login; fixed search_path everywhere.
begin;
select plan(4);

select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prosecdef and has_function_privilege('anon', p.oid, 'execute')),
  0, 'no SECURITY DEFINER function executable by anon');
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prokind = 'f' and p.proconfig is null
             and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')),
  0, 'every public function pins search_path');
select ok(has_function_privilege('authenticated', 'public.log_event(text, jsonb)', 'execute'), 'signed-in users can still log');
select ok(has_function_privilege('service_role', 'public.log_event(text, jsonb)', 'execute'), 'Edge Functions can still log');

select * from finish();
rollback;
