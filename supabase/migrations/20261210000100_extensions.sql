-- Extensions used across the backend.
-- pgTAP is intentionally absent: `supabase test db` provides it locally, so it never reaches production.
create extension if not exists pg_cron;
create extension if not exists pg_net;
create extension if not exists unaccent with schema extensions;
create extension if not exists btree_gist with schema extensions;
