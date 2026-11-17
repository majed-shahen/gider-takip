-- 0002_auth_profiles.sql
-- Creates a profiles row automatically when someone signs up.

begin;

-- Runs as the table owner (security definer) because the sign-up happens
-- before the user has any rights on public.profiles.
-- search_path is empty, so every name is written with its schema.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    -- 1. display_name sent at sign-up (options.data in supabase_flutter)
    -- 2. the part of the email before '@'
    -- 3. a fallback, e.g. for phone sign-ups without an email
    coalesce(
      nullif(btrim(new.raw_user_meta_data ->> 'display_name'), ''),
      nullif(split_part(new.email, '@', 1), ''),
      'Kullanıcı'
    )
  );
  return new;
end;
$$;

-- Only the trigger should run this function, never an app user.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Users created before this trigger existed (e.g. test users added in the
-- dashboard) get their profile now. Safe to run more than once.
insert into public.profiles (id, display_name)
select
  u.id,
  coalesce(
    nullif(btrim(u.raw_user_meta_data ->> 'display_name'), ''),
    nullif(split_part(u.email, '@', 1), ''),
    'Kullanıcı'
  )
from auth.users u
on conflict (id) do nothing;

commit;
