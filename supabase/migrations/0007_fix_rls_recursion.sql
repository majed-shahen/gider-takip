-- 0007_fix_rls_recursion.sql
-- Fixes "infinite recursion detected in policy for relation expenses".
--
-- Cause (found by supabase/tests/rls_check.sql):
--   The insert policy on expenses checked receipt_id with
--     exists (select … from receipts …)
--   and the read policy on receipts checked
--     exists (select … from expenses …).
--   When Postgres plans an INSERT into expenses it expands the policies of
--   every table those subqueries read: expenses → receipts → expenses.
--   It sees expenses a second time and stops with the recursion error.
--   This happened on EVERY insert into expenses (even with receipt_id null),
--   because the check happens while planning, before any row is looked at.
--
-- Fix: policies no longer read other RLS tables directly. They call small
-- security definer helpers instead. A function body is not expanded while
-- planning, and the helper reads the tables as their owner (RLS skipped),
-- so no loop can form. Each helper repeats the matching RLS rule by hand.
--
-- Rule for future policies: a policy may read another table directly only if
-- that table's own policies read no other table (today: categories and
-- group_members). Everything else goes through a definer helper.
--
-- Only the policies listed below are replaced; their names and meaning stay
-- the same as in 0004.

begin;

-- ===========================================================================
-- Helpers (all: stable, security definer, search_path = '', for the caller)
-- ===========================================================================

-- Same rule as the "expenses: read own personal and group" policy.
create function public.can_read_expense(p_expense_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.expenses e
    where e.id = p_expense_id
      and (
        (e.group_id is null and e.user_id = auth.uid())
        or (e.group_id is not null and public.is_group_member(e.group_id))
      )
  );
$$;

-- The caller owns the receipt.
create function public.owns_receipt(p_receipt_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.receipts r
    where r.id = p_receipt_id
      and r.user_id = auth.uid()
  );
$$;

-- The caller owns the receipt, or it belongs to a group expense of a group
-- the caller is a current member of (the "Ortak" part of a scanned receipt).
create function public.can_read_receipt(p_receipt_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.receipts r
    where r.id = p_receipt_id
      and (
        r.user_id = auth.uid()
        or exists (
          select 1
          from public.expenses e
          where e.receipt_id = r.id
            and e.group_id is not null
            and public.is_group_member(e.group_id)
        )
      )
  );
$$;

-- The bill is the caller's own personal bill (for paying it as a personal
-- expense). Not part of the loop, but keeps the expenses insert policy free
-- of table lookups so no future policy can loop back into it.
create function public.is_own_personal_bill(p_bill_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.bills b
    where b.id = p_bill_id
      and b.group_id is null
      and b.user_id = auth.uid()
  );
$$;

-- The recurring item is the caller's own personal one.
create function public.is_own_personal_recurring(p_recurring_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.recurring_expenses re
    where re.id = p_recurring_id
      and re.group_id is null
      and re.user_id = auth.uid()
  );
$$;

revoke execute on function
  public.can_read_expense(uuid),
  public.owns_receipt(uuid),
  public.can_read_receipt(uuid),
  public.is_own_personal_bill(uuid),
  public.is_own_personal_recurring(uuid)
from public, anon;

grant execute on function
  public.can_read_expense(uuid),
  public.owns_receipt(uuid),
  public.can_read_receipt(uuid),
  public.is_own_personal_bill(uuid),
  public.is_own_personal_recurring(uuid)
to authenticated;

-- ===========================================================================
-- expenses: insert policy (the one that caused the loop)
-- ===========================================================================

drop policy "expenses: create own personal" on public.expenses;
create policy "expenses: create own personal" on public.expenses
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and group_id is null
    and exists (select 1 from public.categories c where c.id = category_id)
    and (receipt_id is null or public.owns_receipt(receipt_id))
    and (bill_id is null or public.is_own_personal_bill(bill_id))
    and (recurring_id is null or public.is_own_personal_recurring(recurring_id))
  );

-- ===========================================================================
-- expense_shares: read through the helper, not a query on expenses
-- ===========================================================================

drop policy "expense_shares: read with expense" on public.expense_shares;
create policy "expense_shares: read with expense" on public.expense_shares
  for select to authenticated
  using (public.can_read_expense(expense_id));

-- ===========================================================================
-- receipts and receipt_items
-- ===========================================================================

drop policy "receipts: read own or group-linked" on public.receipts;
create policy "receipts: read own or group-linked" on public.receipts
  for select to authenticated
  using (public.can_read_receipt(id));

drop policy "receipt_items: read with receipt" on public.receipt_items;
create policy "receipt_items: read with receipt" on public.receipt_items
  for select to authenticated
  using (public.can_read_receipt(receipt_id));

drop policy "receipt_items: create on own receipt" on public.receipt_items;
create policy "receipt_items: create on own receipt" on public.receipt_items
  for insert to authenticated
  with check (
    public.owns_receipt(receipt_id)
    and exists (select 1 from public.categories c where c.id = category_id)
  );

drop policy "receipt_items: update on own receipt" on public.receipt_items;
create policy "receipt_items: update on own receipt" on public.receipt_items
  for update to authenticated
  using (public.owns_receipt(receipt_id))
  with check (
    public.owns_receipt(receipt_id)
    and exists (select 1 from public.categories c where c.id = category_id)
  );

drop policy "receipt_items: delete on own receipt" on public.receipt_items;
create policy "receipt_items: delete on own receipt" on public.receipt_items
  for delete to authenticated
  using (public.owns_receipt(receipt_id));

-- ===========================================================================
-- bank_transactions: linked expense checked through the helper
-- ===========================================================================

drop policy "bank_transactions: create own" on public.bank_transactions;
create policy "bank_transactions: create own" on public.bank_transactions
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (expense_id is null or public.can_read_expense(expense_id))
  );

drop policy "bank_transactions: update own" on public.bank_transactions;
create policy "bank_transactions: update own" on public.bank_transactions
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and (expense_id is null or public.can_read_expense(expense_id))
  );

commit;
