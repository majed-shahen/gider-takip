-- 0009_bill_payment_functions.sql
-- Paying a bill = mark the bill paid + record its expense. Done in two app
-- calls, a lost connection in between could leave a paid bill without an
-- expense (or the reverse). These functions do both in one transaction.
--
-- SECURITY INVOKER (the default, written out on purpose): they run with the
-- caller's rights, so all RLS policies and guard triggers still apply. A user
-- can only pay / undo bills that RLS already lets them update.
-- search_path is empty, so every name is written with its schema.
--
-- Group bills raise 'group_bills_later' for now; they will use
-- add_group_expense when groups are built.
--
-- Recurring expenses (rent) need no function: the app inserts this month's
-- expense with upsert "ignore duplicates" on the plain unique constraint
-- expenses_recurring_month_unique (recurring_id, recurring_month) from 0001.

begin;

-- Marks the bill paid by the caller and records ONE expense for it.
-- Calling it again for a paid bill changes nothing and returns the same
-- expense id (unique(bill_id) on expenses backs this up).
-- p_title / p_badge: display text from the app, e.g. 'Elektrik faturası', 'El'.
create function public.mark_bill_paid(p_bill_id uuid, p_title text, p_badge text)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid        uuid := auth.uid();
  v_bill       public.bills%rowtype;
  v_expense_id uuid;
  v_category   uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- RLS: only bills the caller may see. "for update" locks the row so two
  -- taps at the same time can't both insert an expense.
  select * into v_bill from public.bills where id = p_bill_id for update;
  if not found then
    raise exception 'bill_not_found';
  end if;
  if v_bill.group_id is not null then
    raise exception 'group_bills_later';
  end if;

  -- Already paid: return its expense.
  select e.id into v_expense_id from public.expenses e where e.bill_id = p_bill_id;
  if v_expense_id is not null then
    return v_expense_id;
  end if;

  select c.id into v_category from public.categories c where c.key = 'fatura';

  update public.bills
  set paid_at = now(), paid_by = v_uid
  where id = p_bill_id;

  insert into public.expenses (user_id, title, amount_kurus, category_id, spent_at, badge, source, bill_id)
  values (v_uid, p_title, v_bill.amount_kurus, v_category, now(), p_badge, 'manual', p_bill_id)
  returning id into v_expense_id;

  return v_expense_id;
end;
$$;

-- "Geri al": removes the bill's expense and marks the bill unpaid again.
create function public.undo_bill_paid(p_bill_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_signed_in';
  end if;

  perform 1 from public.bills where id = p_bill_id for update;
  if not found then
    raise exception 'bill_not_found';
  end if;

  delete from public.expenses where bill_id = p_bill_id;

  update public.bills
  set paid_at = null, paid_by = null
  where id = p_bill_id;
end;
$$;

-- Only signed-in users (Supabase grants new functions to everyone by default).
revoke execute on function
  public.mark_bill_paid(uuid, text, text),
  public.undo_bill_paid(uuid)
from public, anon;

grant execute on function
  public.mark_bill_paid(uuid, text, text),
  public.undo_bill_paid(uuid)
to authenticated;

commit;
