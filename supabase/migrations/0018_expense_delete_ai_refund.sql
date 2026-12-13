-- 0018_expense_delete_ai_refund.sql
-- Task 37: deleting expenses, and a failed AI report no longer uses one of
-- the day's 3 reports.
--   1. delete_expense(expense_id): deletes one expense with the app's rules.
--      Refused for someone else's expense ('not_expense_payer': in a group
--      only the payer, who created it, can delete), for a paid bill
--      ('bill_expense_use_undo': Faturalar's "Geri al" does it) and for a
--      recurring item's expense ('recurring_expense_cannot_delete').
--      A receipt expense also cleans up its receipt:
--        * if the receipt's other side still exists (Ben + Ortak receipt),
--          only this side's items go; the receipt keeps the other side's
--          total and discount (same formula as reset_personal_data, 0014)
--          and its photo;
--        * otherwise the receipt goes too (items by cascade) and its photo
--          path is returned, so the app deletes the file through Storage.
--      Shares go by cascade, so group balances follow at once. A linked bank
--      suggestion keeps its status (expense_id becomes null), so the SMS
--      isn't suggested again.
--      Security INVOKER: RLS still applies to every statement (the existing
--      "expenses: creator deletes" and "receipts: … own" policies), the
--      checks above only give clear error codes. A direct REST delete by
--      another member is refused by the same policy.
--   2. ai_report_runs.refunded_at + refund_ai_report_run(month): the
--      monthly-report Edge Function calls it when the model failed or timed
--      out, so that try doesn't count toward the 3 per day. It refunds only
--      the newest run for that month from the last 10 minutes, and only if
--      no report was saved after it (a successful report can't be refunded).
--      claim_ai_report_run now counts only unrefunded runs (< 3), plus a cap
--      of 6 attempts a day in total, so failures can't call the model
--      without limit. save_ai_report needs an unrefunded run.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. delete_expense()
-- ---------------------------------------------------------------------------

create or replace function public.delete_expense(p_expense_id uuid)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid         uuid := auth.uid();
  v_e           public.expenses%rowtype;
  v_receipt     public.receipts%rowtype;
  v_keep_shared boolean;
  v_kept_amount bigint;
  v_kept_items  bigint;
  v_photo       text;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- RLS: only an expense the caller can read is found.
  select * into v_e from public.expenses e where e.id = p_expense_id;
  if not found then
    raise exception 'expense_not_found';
  end if;
  if v_e.user_id <> v_uid then
    raise exception 'not_expense_payer';
  end if;
  if v_e.bill_id is not null then
    raise exception 'bill_expense_use_undo';
  end if;
  if v_e.recurring_id is not null then
    raise exception 'recurring_expense_cannot_delete';
  end if;
  if v_e.group_id is not null and not public.is_group_member(v_e.group_id) then
    raise exception 'not_a_member';
  end if;

  delete from public.expenses e where e.id = v_e.id;
  if not found then
    raise exception 'expense_not_found';
  end if;

  if v_e.receipt_id is null then
    return null;
  end if;

  select * into v_receipt
  from public.receipts r
  where r.id = v_e.receipt_id and r.user_id = v_uid
  for update;
  if not found then
    return null;
  end if;

  -- What the receipt's other side still records (0 = no other side).
  select coalesce(sum(o.amount_kurus), 0) into v_kept_amount
  from public.expenses o
  where o.receipt_id = v_receipt.id;

  if v_kept_amount > 0 then
    -- Deleting the personal side keeps the Ortak items, and the reverse.
    v_keep_shared := v_e.group_id is null;

    select coalesce(sum(i.total_kurus), 0) into v_kept_items
    from public.receipt_items i
    where i.receipt_id = v_receipt.id and i.is_shared = v_keep_shared;

    update public.receipts r
    set total_kurus = v_kept_amount,
        discount_kurus = greatest(0, v_kept_items - v_kept_amount)
    where r.id = v_receipt.id;

    delete from public.receipt_items i
    where i.receipt_id = v_receipt.id and i.is_shared <> v_keep_shared;
  else
    delete from public.receipts r where r.id = v_receipt.id;
    v_photo := v_receipt.image_path;
  end if;

  return v_photo;
end;
$$;

revoke execute on function public.delete_expense(uuid) from public, anon;
grant execute on function public.delete_expense(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. AI report refunds
-- ---------------------------------------------------------------------------

alter table public.ai_report_runs
  add column if not exists refunded_at timestamptz;

-- Same as 0016, but refunded runs don't count toward the 3, and there is a
-- cap of 6 attempts a day in total.
create or replace function public.claim_ai_report_run(p_month date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_today    timestamptz := date_trunc('day', now() at time zone 'Europe/Istanbul')
                            at time zone 'Europe/Istanbul';
  v_counted  integer;
  v_attempts integer;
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

  select count(*) filter (where r.refunded_at is null), count(*)
  into v_counted, v_attempts
  from public.ai_report_runs r
  where r.user_id = v_uid and r.created_at >= v_today;

  if v_counted >= 3 or v_attempts >= 6 then
    raise exception 'ai_report_daily_limit';
  end if;

  insert into public.ai_report_runs (user_id, month) values (v_uid, p_month);
end;
$$;

-- Returns true when a run was refunded.
create or replace function public.refund_ai_report_run(p_month date)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_run public.ai_report_runs%rowtype;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  perform pg_advisory_xact_lock(hashtext('ai_report_runs:' || v_uid::text));

  select * into v_run
  from public.ai_report_runs r
  where r.user_id = v_uid and r.month = p_month
    and r.refunded_at is null
    and r.created_at >= now() - interval '10 minutes'
  order by r.created_at desc
  limit 1;
  if not found then
    return false;
  end if;

  -- A report saved after this run means it worked: nothing to refund.
  if exists (
    select 1 from public.ai_insights i
    where i.user_id = v_uid and i.month = p_month and i.created_at >= v_run.created_at
  ) then
    return false;
  end if;

  update public.ai_report_runs r set refunded_at = now() where r.id = v_run.id;
  return true;
end;
$$;

-- Same as 0016, but the run must not be refunded.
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
      and r.refunded_at is null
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

revoke execute on function public.refund_ai_report_run(date) from public, anon;
grant execute on function public.refund_ai_report_run(date) to authenticated;

commit;
