-- 0008_fix_receipts_returning.sql
-- Fixes "new row violates row-level security policy for table receipts" on
-- INSERT ... RETURNING (found by supabase/tests/rls_check.sql after 0007).
--
-- Cause:
--   With RETURNING, Postgres also requires the NEW row to pass the table's
--   SELECT policy (otherwise RETURNING could leak rows you may not read).
--   0007 changed the receipts read policy to "using (can_read_receipt(id))".
--   That helper looks the receipt up by id in the receipts table. A STABLE
--   function sees the data as it was when the statement started, so the row
--   being inserted isn't there yet -> false -> the insert fails.
--   supabase_flutter's .insert(...).select() uses RETURNING, so the app
--   would have hit this too.
--
-- Fix: check the row's own column first. The owner case is decided by
-- user_id on the row itself; the helper is only needed for group members
-- reading someone else's receipt, and those rows already exist.
--
-- Rule: a read policy must never depend only on a helper that looks up the
-- row being checked. Every other policy changed in 0007 looks up a parent
-- or another row (receipt of an item, expense of a share / bank
-- transaction), which already exists, so they are not affected.

begin;

drop policy "receipts: read own or group-linked" on public.receipts;
create policy "receipts: read own or group-linked" on public.receipts
  for select to authenticated
  using (user_id = (select auth.uid()) or public.can_read_receipt(id));

commit;
