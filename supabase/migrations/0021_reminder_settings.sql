-- 0021_reminder_settings.sql
-- Task 40: when bill reminders arrive, saved on the profile so they survive
-- a reinstall.
--
--   reminder_days_before  1–14: the first reminder, days before the due day.
--   reminder_every_days   1–7 and <= days_before: then every N days; the due
--                         day itself always gets one.
--   reminder_times        1–3 different times a day, as minutes after
--                         midnight (600 = 10:00), each a multiple of 5.
--
-- The defaults are the old fixed rule: 3 days before and on the due day, at
-- 10:00. No new policies: "profiles: read own / update own" (0004) already
-- limit the row to its owner; the CHECK constraints refuse invalid values
-- even when the app is bypassed.

begin;

-- 1–3 values, each 0–1435 (23:55) and a multiple of 5, all different.
-- Immutable, so a CHECK constraint may call it.
create function public.valid_reminder_times(p_times smallint[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_times is not null
     and cardinality(p_times) between 1 and 3
     and array_ndims(p_times) = 1
     and not exists (
       select 1 from unnest(p_times) t
       where t is null or t < 0 or t > 1435 or t % 5 <> 0
     )
     and (select count(distinct t) from unnest(p_times) t) = cardinality(p_times);
$$;

alter table public.profiles
  add column reminder_days_before smallint not null default 3,
  add column reminder_every_days  smallint not null default 3,
  add column reminder_times       smallint[] not null default '{600}',
  add constraint profiles_reminder_days_check
    check (reminder_days_before between 1 and 14),
  add constraint profiles_reminder_every_check
    check (reminder_every_days between 1 and 7
           and reminder_every_days <= reminder_days_before),
  add constraint profiles_reminder_times_check
    check (public.valid_reminder_times(reminder_times));

commit;
