begin;
select plan(4);
select has_extension('pg_cron');
select has_extension('pg_net');
select has_extension('unaccent');
select has_extension('btree_gist');
select * from finish();
rollback;
