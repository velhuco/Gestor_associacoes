-- Security review 2026-12-12: remove rights that row-level security does not cover.
-- TRUNCATE empties a whole table whatever the policies; TRIGGER and REFERENCES are never needed by the apps.
-- The anonymous role needs no table at all (the apps sign in first).
revoke truncate, trigger, references on all tables in schema public from anon, authenticated;
revoke all on all tables in schema public from anon;
alter default privileges in schema public revoke truncate, trigger, references on tables from anon, authenticated;
alter default privileges for role postgres in schema public revoke truncate, trigger, references on tables from anon, authenticated;
