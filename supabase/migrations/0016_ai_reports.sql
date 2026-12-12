-- 0016_ai_reports.sql
-- The AI monthly report on Rapor (task 33). The monthly-report Edge Function
-- runs as the user (no service-role key), so it can only write through the
-- two functions below.
--   1. ai_insights.title: the bold first words of each card ("Kafe harcaman
--      arttı."), and length limits on the text.
--   2. ai_report_runs: one row per generation. Backs the daily limit (3 per
--      user per day in total: the first "AI raporu oluştur" and every
--      "Yenile"). Readable by the owner only; nobody can insert or delete
--      directly. The resets (0014/0015) don't touch it, so resetting can't
--      get around the limit.
--   3. claim_ai_report_run(month): counts a generation, or raises
--      'ai_report_daily_limit'. The Edge Function calls it BEFORE the model,
--      so a failed model call still counts (protects the free quota).
--   4. save_ai_report(month, insights): replaces the month's cards. Only
--      after a claim for the same month in the last 10 minutes
--      ('ai_report_not_claimed'), so every saved report went through a
--      counted run.
--
-- Security definer (there are no write policies), so every statement is
-- limited to auth.uid()'s own rows; there is no user parameter.
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. ai_insights.title + length limits
-- ---------------------------------------------------------------------------

alter table public.ai_insights
  add column if not exists title text;

alter table public.ai_insights
  drop constraint if exists ai_insights_title_clean,
  add constraint ai_insights_title_clean
    check (title is null or (btrim(title) <> '' and char_length(title) <= 60)),
  drop constraint if exists ai_insights_text_length,
  add constraint ai_insights_text_length
    check (btrim(text) <> '' and char_length(text) <= 300);

-- ---------------------------------------------------------------------------
-- 2. ai_report_runs
-- ---------------------------------------------------------------------------

create table if not exists public.ai_report_runs (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles (id) on delete cascade,
  month      date not null check (extract(day from month) = 1),
  created_at timestamptz not null default now()
);

create index if not exists ai_report_runs_user_created_idx
  on public.ai_report_runs (user_id, created_at);

alter table public.ai_report_runs enable row level security;

drop policy if exists "ai_report_runs: read own" on public.ai_report_runs;
create policy "ai_report_runs: read own" on public.ai_report_runs
  for select to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- 3. claim_ai_report_run()
-- ---------------------------------------------------------------------------

create or replace function public.claim_ai_report_run(p_month date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := auth.uid();
  v_today timestamptz := date_trunc('day', now() at time zone 'Europe/Istanbul')
                         at time zone 'Europe/Istanbul';
  v_runs  integer;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;
  if p_month is null or extract(day from p_month) <> 1
     or p_month > date_trunc('month', now() at time zone 'Europe/Istanbul')::date then
    raise exception 'bad_month';
  end if;

  -- Two parallel calls must not both see 2 and both pass.
  perform pg_advisory_xact_lock(hashtext('ai_report_runs:' || v_uid::text));

  select count(*) into v_runs
  from public.ai_report_runs r
  where r.user_id = v_uid and r.created_at >= v_today;

  if v_runs >= 3 then
    raise exception 'ai_report_daily_limit';
  end if;

  insert into public.ai_report_runs (user_id, month) values (v_uid, p_month);
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. save_ai_report()
-- ---------------------------------------------------------------------------

-- p_insights: [{"kind": "trend", "title": "...", "text": "..."}, ...], 1–4.
create or replace function public.save_ai_report(p_month date, p_insights jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  if not exists (
    select 1 from public.ai_report_runs r
    where r.user_id = v_uid and r.month = p_month
      and r.created_at >= now() - interval '10 minutes'
  ) then
    raise exception 'ai_report_not_claimed';
  end if;

  if jsonb_typeof(p_insights) is distinct from 'array'
     or jsonb_array_length(p_insights) not between 1 and 4 then
    raise exception 'bad_insights';
  end if;

  delete from public.ai_insights where user_id = v_uid and month = p_month;

  -- Kind / title / text are checked by the table's constraints.
  insert into public.ai_insights (user_id, month, kind, position, title, text)
  select v_uid, p_month, x.value ->> 'kind', (x.ordinality - 1)::smallint,
         nullif(btrim(x.value ->> 'title'), ''), btrim(x.value ->> 'text')
  from jsonb_array_elements(p_insights) with ordinality as x(value, ordinality);
end;
$$;

revoke execute on function public.claim_ai_report_run(date),
                           public.save_ai_report(date, jsonb)
  from public, anon;
grant execute on function public.claim_ai_report_run(date),
                          public.save_ai_report(date, jsonb)
  to authenticated;

commit;
