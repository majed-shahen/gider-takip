-- supabase/tests/wipe_all_data.sql
-- ONE-OFF script, NOT a migration. Deletes ALL user data from the public
-- schema before real testing. Paste the whole file into the Supabase SQL
-- Editor and run it once (after migrations 0001–0025).
--
-- Keeps: the schema, functions, triggers, RLS policies and the 10 built-in
-- categories (user_id is null). Does NOT touch auth.users or Storage files:
-- delete those from the dashboard (Authentication > Users, Storage > receipts).
--
-- Why DELETE and not TRUNCATE ... CASCADE: categories references profiles,
-- so "truncate profiles cascade" would also empty categories, built-ins
-- included. DELETE only removes the rows we name.
--
-- Order: children before parents, so no "on delete restrict" foreign key
-- (categories, ledger_entries) blocks a delete, and no "on delete set null"
-- has to update a row that is about to be deleted anyway.
--
-- Runs in one transaction: if any statement fails, nothing is deleted.
-- The SQL Editor runs as postgres, so RLS doesn't limit these deletes.

begin;

-- Bank SMS rows point at expenses (set null).
delete from public.bank_transactions;

-- Shares point at ledger entries (restrict) and at expenses.
delete from public.expense_shares;

-- Expenses point at receipts, bills, recurring items and categories.
delete from public.expenses;

delete from public.ledger_entries;
delete from public.settlements;

-- Receipt items point at categories (restrict).
delete from public.receipt_items;
delete from public.receipts;

delete from public.bills;
delete from public.recurring_expenses;

delete from public.budget_categories;
delete from public.budgets;

delete from public.shopping_list_items;

-- AI monthly reports and their run log, daily scan counter.
delete from public.ai_insights;
delete from public.ai_report_runs;
delete from public.receipt_scans;

delete from public.group_members;
delete from public.groups;

-- Custom categories only; built-ins have user_id null.
delete from public.categories where user_id is not null;

-- Last: everything above references profiles.
delete from public.profiles;

-- Safety net: if the built-ins are not exactly the 10 from 0006_seed.sql,
-- undo everything.
do $$
declare
  v_builtin int;
begin
  select count(*) into v_builtin from public.categories where user_id is null;
  if v_builtin <> 10 then
    raise exception 'expected 10 built-in categories, found %', v_builtin;
  end if;
end;
$$;

commit;

-- Remaining row counts: every row 0, except categories (10).
select 'bank_transactions'   as table_name, count(*) as remaining_rows from public.bank_transactions
union all select 'expense_shares',      count(*) from public.expense_shares
union all select 'expenses',            count(*) from public.expenses
union all select 'ledger_entries',      count(*) from public.ledger_entries
union all select 'settlements',         count(*) from public.settlements
union all select 'receipt_items',       count(*) from public.receipt_items
union all select 'receipts',            count(*) from public.receipts
union all select 'bills',               count(*) from public.bills
union all select 'recurring_expenses',  count(*) from public.recurring_expenses
union all select 'budget_categories',   count(*) from public.budget_categories
union all select 'budgets',             count(*) from public.budgets
union all select 'shopping_list_items', count(*) from public.shopping_list_items
union all select 'ai_insights',         count(*) from public.ai_insights
union all select 'ai_report_runs',      count(*) from public.ai_report_runs
union all select 'receipt_scans',       count(*) from public.receipt_scans
union all select 'group_members',       count(*) from public.group_members
union all select 'groups',              count(*) from public.groups
union all select 'categories (custom)', count(*) from public.categories where user_id is not null
union all select 'categories (built-in, expect 10)', count(*) from public.categories where user_id is null
union all select 'profiles',            count(*) from public.profiles;
