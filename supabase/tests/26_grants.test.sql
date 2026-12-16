begin;
select plan(3);

-- Signed-in and anonymous callers never get table-wide destructive or structural rights,
-- which row-level security does not cover (TRUNCATE empties a table regardless of policies).
select is((select count(*) from information_schema.role_table_grants
           where table_schema = 'public' and grantee in ('anon', 'authenticated')
             and privilege_type in ('TRUNCATE', 'TRIGGER', 'REFERENCES')),
  0::bigint, 'no TRUNCATE, TRIGGER or REFERENCES for anon or authenticated on public tables');

select is((select count(*) from information_schema.role_table_grants
           where table_schema = 'public' and grantee = 'anon'),
  0::bigint, 'anon has no rights on any public table');

-- Tables created later inherit the same rule.
create table public.zz_grants_probe (id int);
select is((select count(*) from information_schema.role_table_grants
           where table_name = 'zz_grants_probe' and grantee in ('anon', 'authenticated')
             and privilege_type in ('TRUNCATE', 'TRIGGER', 'REFERENCES')),
  0::bigint, 'a new table gets no TRUNCATE, TRIGGER or REFERENCES either');

select * from finish();
rollback;
