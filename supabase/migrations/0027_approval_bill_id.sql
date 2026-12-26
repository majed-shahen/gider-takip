-- 0027_approval_bill_id.sql
-- Task 50: a group bill I added and paid myself waits for the others (0026).
-- If they reject it (or haven't answered yet) the payer can undo the payment
-- with undo_bill_paid(), which already allows it (only the payer, any
-- approval state). The app only needs to know which approval rows belong to
-- a bill, so my_approvals() also returns the expense's bill_id.
--
-- As 0024, plus bill_id as the last column (null for ledger lines and other
-- expenses). Adding a column changes the return type, so the function is
-- dropped and created again. Older apps read rows by key: the extra column
-- does them no harm. Safe to run again.
--
-- search_path is empty, so every name is written with its schema.

begin;

drop function if exists public.my_approvals();

create function public.my_approvals()
returns table (
  direction     text,
  kind          text,
  id            uuid,
  group_id      uuid,
  other_id      uuid,
  label         text,
  receipt_id    uuid,
  amount_kurus  bigint,
  i_owe         boolean,
  approval      text,
  reject_reason text,
  line_date     timestamptz,
  bill_id       uuid   -- 0027
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;

  return query
  -- Incoming: I paid, someone else entered it.
  select 'incoming', 'expense', e.id, e.group_id, e.created_by, e.title, e.receipt_id,
         e.amount_kurus, false, e.approval, e.reject_reason, e.spent_at, e.bill_id
  from public.expenses e
  where e.user_id = v_me and e.created_by <> v_me and e.approval = 'pending'
    and public.is_group_member(e.group_id)
  union all
  -- Incoming: my share.
  select 'incoming', 'expense', e.id, e.group_id, coalesce(e.created_by, e.user_id),
         e.title, e.receipt_id, s.share_kurus, true, s.approval, s.reject_reason, e.spent_at,
         e.bill_id
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  where s.user_id = v_me and s.approval = 'pending' and e.approval <> 'rejected'
    and public.is_group_member(e.group_id)
  union all
  -- Incoming: a manual line someone else added about me.
  select 'incoming', 'ledger', le.id, le.group_id, le.created_by, coalesce(le.note, ''), null,
         le.amount_kurus, le.debtor_id = v_me, le.approval, le.reject_reason,
         (le.entry_date + time '12:00') at time zone 'Europe/Istanbul', null::uuid
  from public.ledger_entries le
  where (le.creditor_id = v_me or le.debtor_id = v_me) and le.created_by <> v_me
    and le.approval = 'pending'
    and public.is_group_member(le.group_id)
  union all
  -- Outgoing: the payer's consent to what I entered.
  select 'outgoing', 'expense', e.id, e.group_id, e.user_id, e.title, e.receipt_id,
         e.amount_kurus, false, e.approval, e.reject_reason, e.spent_at, e.bill_id
  from public.expenses e
  where e.created_by = v_me and e.user_id <> v_me and e.approval in ('pending', 'rejected')
    and public.is_group_member(e.group_id)
  union all
  -- Outgoing: other members' shares of what I entered.
  select 'outgoing', 'expense', e.id, e.group_id, s.user_id, e.title, e.receipt_id,
         s.share_kurus, false, s.approval, s.reject_reason, e.spent_at, e.bill_id
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  where e.created_by = v_me and s.user_id <> v_me
    and s.approval in ('pending', 'rejected') and e.approval <> 'rejected'
    and public.is_group_member(e.group_id)
  union all
  -- Outgoing: my manual lines.
  select 'outgoing', 'ledger', le.id, le.group_id,
         case when le.creditor_id = v_me then le.debtor_id else le.creditor_id end,
         coalesce(le.note, ''), null, le.amount_kurus, le.debtor_id = v_me,
         le.approval, le.reject_reason,
         (le.entry_date + time '12:00') at time zone 'Europe/Istanbul', null::uuid
  from public.ledger_entries le
  where le.created_by = v_me and le.approval in ('pending', 'rejected')
    and public.is_group_member(le.group_id);
end;
$$;

revoke execute on function public.my_approvals() from public, anon;
grant execute on function public.my_approvals() to authenticated;

commit;
