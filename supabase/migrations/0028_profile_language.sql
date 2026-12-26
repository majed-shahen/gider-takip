-- 0028_profile_language.sql
-- Task 51: the app's language on the profile, so the server knows it and a
-- second phone starts in it. Null: never chosen (the app then follows the
-- phone's language). The phone keeps a copy for a fast start.
--
-- No new policy: "profiles: update own" (0004) already lets only the owner
-- change their row. Safe to run again.

begin;

alter table public.profiles
  add column if not exists language text;

alter table public.profiles
  drop constraint if exists profiles_language_check;
alter table public.profiles
  add constraint profiles_language_check
  check (language is null or language in ('tr', 'en'));

commit;
