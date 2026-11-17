-- 0004_rls.sql
-- Row Level Security: who can read and write what (docs/database.md §3).
--
-- How to read this file:
--   * With RLS on, a row is invisible / not writable unless a policy allows it.
--     A table with no INSERT policy can't be inserted into by app users.
--   * "using" filters which existing rows a command can see or touch.
--     "with check" is what a new or changed row must satisfy.
--   * Policies are "to authenticated": signed-out users get nothing.
--   * (select auth.uid()) is written in brackets so Postgres calls it once per
--     query, not once per row (Supabase's performance advice).
--   * "Member" means a current member (is_group_member, see 0003).
--   * The SQL Editor and the service role skip RLS.
--
-- NOTE: some policies in this file are replaced by 0007_fix_rls_recursion.sql
-- (inserts into expenses failed with "infinite recursion detected in policy":
-- expenses → receipts → expenses). Replaced there, same names:
--   "expenses: create own personal", "expense_shares: read with expense",
--   "receipts: read own or group-linked", all four "receipt_items: …"
--   policies, "bank_transactions: create own", "bank_transactions: update own".
-- Read 0007 for their current definitions. "receipts: read own or
-- group-linked" was replaced again in 0008_fix_receipts_returning.sql
-- (INSERT ... RETURNING failed); 0008 has its current definition.

begin;

-- ---------------------------------------------------------------------------
-- Turn RLS on for every table
-- ---------------------------------------------------------------------------

alter table public.profiles            enable row level security;
alter table public.categories          enable row level security;
alter table public.groups              enable row level security;
alter table public.group_members       enable row level security;
alter table public.receipts            enable row level security;
alter table public.receipt_items       enable row level security;
alter table public.bills               enable row level security;
alter table public.recurring_expenses  enable row level security;
alter table public.expenses            enable row level security;
alter table public.expense_shares      enable row level security;
alter table public.budget_limits       enable row level security;
alter table public.settlements         enable row level security;
alter table public.bank_transactions   enable row level security;
alter table public.shopping_list_items enable row level security;
alter table public.ai_insights         enable row level security;

-- ---------------------------------------------------------------------------
-- profiles: own row only. Co-members' names come from
-- group_member_profiles() (0003), which never exposes income.
-- Rows are created by the sign-up trigger and deleted with the auth user.
-- ---------------------------------------------------------------------------

create policy "profiles: read own" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

create policy "profiles: update own" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- categories: built-ins readable by everyone signed in, never editable.
-- Custom ones belong to their owner.
-- ---------------------------------------------------------------------------

create policy "categories: read built-in and own" on public.categories
  for select to authenticated
  using (user_id is null or user_id = (select auth.uid()));

create policy "categories: create own" on public.categories
  for insert to authenticated
  with check (user_id = (select auth.uid()) and key is null);

create policy "categories: update own" on public.categories
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and key is null);

-- Deleting a category that is still used fails (foreign keys: on delete restrict).
create policy "categories: delete own" on public.categories
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- groups: members read; the owner may rename (only the name column, see the
-- grants at the end) or delete. Created only through create_group().
-- ---------------------------------------------------------------------------

create policy "groups: members read" on public.groups
  for select to authenticated
  using (public.is_group_member(id));

create policy "groups: owner renames" on public.groups
  for update to authenticated
  using (public.is_group_owner(id))
  with check (public.is_group_owner(id));

-- Deletes everything in the group (cascade).
create policy "groups: owner deletes" on public.groups
  for delete to authenticated
  using (public.is_group_owner(id));

-- ---------------------------------------------------------------------------
-- group_members: members see each other's membership rows.
-- Changes only through create_group / join_group / leave_group /
-- remove_member, so nobody can make themselves owner.
-- ---------------------------------------------------------------------------

create policy "group_members: members read" on public.group_members
  for select to authenticated
  using (public.is_group_member(group_id));

-- ---------------------------------------------------------------------------
-- expenses
--   Personal (group_id null): owner only.
--   Group: members read; only the creator changes or deletes.
--   Group expenses are created only through add_group_expense(), so the
--   insert policy allows personal rows only.
--   Linked rows (category, receipt, bill, recurring) must be ones the user
--   can see; the subqueries below run with RLS too.
--   guard_expense_update (0003) stops changing owner, group or a group amount.
-- ---------------------------------------------------------------------------

create policy "expenses: read own personal and group" on public.expenses
  for select to authenticated
  using (
    (group_id is null and user_id = (select auth.uid()))
    or (group_id is not null and public.is_group_member(group_id))
  );

create policy "expenses: create own personal" on public.expenses
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and group_id is null
    and exists (select 1 from public.categories c where c.id = category_id)
    and (receipt_id is null
         or exists (select 1 from public.receipts r
                    where r.id = receipt_id and r.user_id = (select auth.uid())))
    and (bill_id is null
         or exists (select 1 from public.bills b
                    where b.id = bill_id and b.group_id is null))
    and (recurring_id is null
         or exists (select 1 from public.recurring_expenses re
                    where re.id = recurring_id and re.group_id is null))
  );

create policy "expenses: creator updates" on public.expenses
  for update to authenticated
  using (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
  )
  with check (
    user_id = (select auth.uid())
    and exists (select 1 from public.categories c where c.id = category_id)
  );

create policy "expenses: creator deletes" on public.expenses
  for delete to authenticated
  using (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
  );

-- ---------------------------------------------------------------------------
-- expense_shares: readable by whoever can read the expense (the subquery
-- uses the expenses policy). Written only by add_group_expense(); deleted
-- together with the expense (cascade).
-- ---------------------------------------------------------------------------

create policy "expense_shares: read with expense" on public.expense_shares
  for select to authenticated
  using (exists (select 1 from public.expenses e where e.id = expense_id));

-- ---------------------------------------------------------------------------
-- receipts and receipt_items: owner only. Group members may also read a
-- receipt (and its items) that belongs to one of their group's expenses.
-- ---------------------------------------------------------------------------

create policy "receipts: read own or group-linked" on public.receipts
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.expenses e
      where e.receipt_id = receipts.id
        and e.group_id is not null
        and public.is_group_member(e.group_id)
    )
  );

create policy "receipts: create own" on public.receipts
  for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy "receipts: update own" on public.receipts
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "receipts: delete own" on public.receipts
  for delete to authenticated
  using (user_id = (select auth.uid()));

create policy "receipt_items: read with receipt" on public.receipt_items
  for select to authenticated
  using (exists (select 1 from public.receipts r where r.id = receipt_id));

create policy "receipt_items: create on own receipt" on public.receipt_items
  for insert to authenticated
  with check (
    exists (select 1 from public.receipts r
            where r.id = receipt_id and r.user_id = (select auth.uid()))
    and exists (select 1 from public.categories c where c.id = category_id)
  );

create policy "receipt_items: update on own receipt" on public.receipt_items
  for update to authenticated
  using (exists (select 1 from public.receipts r
                 where r.id = receipt_id and r.user_id = (select auth.uid())))
  with check (
    exists (select 1 from public.receipts r
            where r.id = receipt_id and r.user_id = (select auth.uid()))
    and exists (select 1 from public.categories c where c.id = category_id)
  );

create policy "receipt_items: delete on own receipt" on public.receipt_items
  for delete to authenticated
  using (exists (select 1 from public.receipts r
                 where r.id = receipt_id and r.user_id = (select auth.uid())));

-- ---------------------------------------------------------------------------
-- bills
--   Personal: owner only.
--   Group: any member reads, creates and updates (marking paid).
--   guard_bill_update (0003) lets non-creators change only the paid fields.
--   Only the creator deletes.
-- ---------------------------------------------------------------------------

create policy "bills: read own personal and group" on public.bills
  for select to authenticated
  using (
    (group_id is null and user_id = (select auth.uid()))
    or (group_id is not null and public.is_group_member(group_id))
  );

create policy "bills: create" on public.bills
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
  );

create policy "bills: update own personal or group" on public.bills
  for update to authenticated
  using (
    (group_id is null and user_id = (select auth.uid()))
    or (group_id is not null and public.is_group_member(group_id))
  )
  with check (
    (group_id is null and user_id = (select auth.uid()))
    or (group_id is not null and public.is_group_member(group_id))
  );

create policy "bills: creator deletes" on public.bills
  for delete to authenticated
  using (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
  );

-- ---------------------------------------------------------------------------
-- recurring_expenses: like bills, but only the creator changes or deletes.
-- ---------------------------------------------------------------------------

create policy "recurring: read own personal and group" on public.recurring_expenses
  for select to authenticated
  using (
    (group_id is null and user_id = (select auth.uid()))
    or (group_id is not null and public.is_group_member(group_id))
  );

create policy "recurring: create" on public.recurring_expenses
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
    and exists (select 1 from public.categories c where c.id = category_id)
  );

create policy "recurring: creator updates" on public.recurring_expenses
  for update to authenticated
  using (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
  )
  with check (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
    and exists (select 1 from public.categories c where c.id = category_id)
  );

create policy "recurring: creator deletes" on public.recurring_expenses
  for delete to authenticated
  using (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
  );

-- ---------------------------------------------------------------------------
-- budget_limits: owner only.
-- ---------------------------------------------------------------------------

create policy "budget_limits: read own" on public.budget_limits
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "budget_limits: create own" on public.budget_limits
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (select 1 from public.categories c where c.id = category_id)
  );

create policy "budget_limits: update own" on public.budget_limits
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and exists (select 1 from public.categories c where c.id = category_id)
  );

create policy "budget_limits: delete own" on public.budget_limits
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- settlements: members read. A member records a payment only if they are
-- the payer or the receiver, and both are current members. No edits; the
-- creator can delete (undo).
-- ---------------------------------------------------------------------------

create policy "settlements: members read" on public.settlements
  for select to authenticated
  using (public.is_group_member(group_id));

create policy "settlements: payer or receiver creates" on public.settlements
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and (from_user_id = (select auth.uid()) or to_user_id = (select auth.uid()))
    and public.is_group_member(group_id)
    and exists (select 1 from public.group_members m
                where m.group_id = settlements.group_id
                  and m.user_id = from_user_id and m.left_at is null)
    and exists (select 1 from public.group_members m
                where m.group_id = settlements.group_id
                  and m.user_id = to_user_id and m.left_at is null)
  );

create policy "settlements: creator deletes" on public.settlements
  for delete to authenticated
  using (created_by = (select auth.uid()) and public.is_group_member(group_id));

-- ---------------------------------------------------------------------------
-- bank_transactions: owner only. A linked expense must be one the user can see.
-- ---------------------------------------------------------------------------

create policy "bank_transactions: read own" on public.bank_transactions
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "bank_transactions: create own" on public.bank_transactions
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (expense_id is null
         or exists (select 1 from public.expenses e where e.id = expense_id))
  );

create policy "bank_transactions: update own" on public.bank_transactions
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and (expense_id is null
         or exists (select 1 from public.expenses e where e.id = expense_id))
  );

create policy "bank_transactions: delete own" on public.bank_transactions
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- shopping_list_items: any member reads, adds, ticks and deletes.
-- ---------------------------------------------------------------------------

create policy "shopping: members read" on public.shopping_list_items
  for select to authenticated
  using (public.is_group_member(group_id));

create policy "shopping: members add" on public.shopping_list_items
  for insert to authenticated
  with check (added_by = (select auth.uid()) and public.is_group_member(group_id));

create policy "shopping: members update" on public.shopping_list_items
  for update to authenticated
  using (public.is_group_member(group_id))
  with check (
    public.is_group_member(group_id)
    and (done_by is null or done_by = (select auth.uid()))
  );

create policy "shopping: members delete" on public.shopping_list_items
  for delete to authenticated
  using (public.is_group_member(group_id));

-- ---------------------------------------------------------------------------
-- ai_insights: owner reads. Written only by an edge function (service role
-- skips RLS), so there are no write policies.
-- ---------------------------------------------------------------------------

create policy "ai_insights: read own" on public.ai_insights
  for select to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- Column rule RLS can't express: the owner may change a group's name only
-- (not its invite code or closed_at). Supabase grants UPDATE on all columns
-- by default, so replace it with UPDATE on "name".
-- ---------------------------------------------------------------------------

revoke update on public.groups from anon, authenticated;
grant update (name) on public.groups to authenticated;

commit;
