-- Phones with no fingerprint or face unlock the app with a pattern drawn in the app.
-- The app reports that mode as 'pattern'.
alter table public.profiles drop constraint profiles_biometric_mode_check;
alter table public.profiles add constraint profiles_biometric_mode_check
  check (biometric_mode in ('strong', 'weak', 'pattern'));
