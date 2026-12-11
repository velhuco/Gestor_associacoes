-- Signed Android builds, published by the release workflow (.github/workflows/release-app.yml).
-- Public read: the APK holds nothing club-specific (each club is set up with its own setup code).
-- No insert/update/delete policies: only the service role used by that workflow can write.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('releases', 'releases', true, 157286400, array['application/vnd.android.package-archive'])
on conflict (id) do nothing;
