-- 0026_security_fixes.sql
-- Task 46: fixes for docs/security-audit.md (the SEC numbers below). Every
-- attack is tried, and must be refused, in supabase/tests/rls_check.sql.
--
-- The main idea: money rows are written only by functions that check who is
-- calling, never by a direct REST insert / update / delete.
--   * mark_bill_paid, undo_bill_paid, save_receipt and delete_expense were
--     SECURITY INVOKER and used the direct write policies this file removes.
--     They are SECURITY DEFINER now (RLS no longer filters for them), so each
--     one checks by hand what RLS checked before.
--   * The guard triggers tell the app from these functions by current_user:
--     'authenticated' for a REST call, the table owner inside a definer
--     function and in a foreign key's ON DELETE SET NULL.
--   * A function that moves a group's balance locks the group row FIRST and
--     checks membership after it (SEC-15), so nobody can leave or be removed
--     between the check and the write. Lock order: group, then bill / entry.
--
-- No signature the app uses changes. Safe to run again. After running it,
-- redeploy scan-receipt at once: the old version logs scans with the direct
-- insert that is refused from now on.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ===========================================================================
-- SEC-01: no direct payments
-- ===========================================================================
-- A debtor could insert "I paid you" without the creditor. Payments are made
-- only by set_line_paid(), by the person who is owed.

drop policy if exists "settlements: payer or receiver creates" on public.settlements;

-- ===========================================================================
-- SEC-02: bill / recurring expenses only through their own functions
-- ===========================================================================
-- They skip approval, so add_group_expense() must not accept the ids (with
-- any amount) from a caller. The old body lives in create_group_expense(),
-- which no client role may run; mark_bill_paid() calls it.
-- record_group_recurring() (0012) inserts its rows itself.

create or replace function public.create_group_expense(
  p_group_id     uuid,
  p_title        text,
  p_amount_kurus bigint,
  p_category_id  uuid,
  p_spent_at     timestamptz,
  p_note         text,
  p_badge        text,
  p_source       public.expense_source,
  p_receipt_id   uuid,
  p_bill_id      uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid        uuid := auth.uid();
  v_expense_id uuid;
  v_count      bigint;
  v_base       bigint;
  v_rest       bigint;
begin
  -- SEC-15: lock first, then check. Otherwise the payer could leave in
  -- between and the split would miss them (and the leftover kuruş).
  perform 1 from public.groups g where g.id = p_group_id for update;

  if not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;
  if p_amount_kurus is null or p_amount_kurus <= 0 then
    raise exception 'amount_must_be_positive';
  end if;

  -- This function skips RLS, so check every linked row by hand.
  if not exists (
    select 1 from public.categories c
    where c.id = p_category_id and (c.user_id is null or c.user_id = v_uid)
  ) then
    raise exception 'invalid_category';
  end if;
  if p_receipt_id is not null and not exists (
    select 1 from public.receipts r where r.id = p_receipt_id and r.user_id = v_uid
  ) then
    raise exception 'invalid_receipt';
  end if;
  if p_bill_id is not null and not exists (
    select 1 from public.bills b where b.id = p_bill_id and b.group_id = p_group_id
  ) then
    raise exception 'invalid_bill';
  end if;

  insert into public.expenses (
    user_id, group_id, title, amount_kurus, category_id, spent_at, note,
    badge, source, receipt_id, bill_id
  )
  values (
    v_uid, p_group_id, p_title, p_amount_kurus, p_category_id, p_spent_at,
    p_note, p_badge, p_source, p_receipt_id, p_bill_id
  )
  returning id into v_expense_id;

  select count(*) into v_count
  from public.group_members m
  where m.group_id = p_group_id and m.left_at is null;

  v_base := p_amount_kurus / v_count;          -- integer division
  v_rest := p_amount_kurus - v_base * v_count;  -- 0 .. v_count - 1

  insert into public.expense_shares (expense_id, user_id, share_kurus)
  select v_expense_id,
         m.user_id,
         v_base + case when m.user_id = v_uid then v_rest else 0 end
  from public.group_members m
  where m.group_id = p_group_id and m.left_at is null;

  return v_expense_id;
end;
$$;

revoke execute on function
  public.create_group_expense(uuid, text, bigint, uuid, timestamptz, text, text,
                              public.expense_source, uuid, uuid)
from public, anon, authenticated;

-- Same signature as 0003, so installed apps keep working. The last three
-- parameters are only accepted as null.
create or replace function public.add_group_expense(
  p_group_id        uuid,
  p_title           text,
  p_amount_kurus    bigint,
  p_category_id     uuid,
  p_spent_at        timestamptz default now(),
  p_note            text default null,
  p_badge           text default null,
  p_source          public.expense_source default 'manual',
  p_receipt_id      uuid default null,
  p_bill_id         uuid default null,
  p_recurring_id    uuid default null,
  p_recurring_month date default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_bill_id is not null or p_recurring_id is not null or p_recurring_month is not null then
    raise exception 'bill_or_recurring_not_allowed';
  end if;
  return public.create_group_expense(
    p_group_id, p_title, p_amount_kurus, p_category_id, p_spent_at, p_note,
    p_badge, p_source, p_receipt_id, null);
end;
$$;

-- As 0023, plus: no bill_id (a paid bill's expense comes from mark_bill_paid).
drop policy if exists "expenses: create own personal" on public.expenses;
create policy "expenses: create own personal" on public.expenses
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and created_by = (select auth.uid())
    and group_id is null
    and bill_id is null
    and exists (select 1 from public.categories c where c.id = category_id)
    and (receipt_id is null or public.owns_receipt(receipt_id))
    and (recurring_id is null or public.is_own_personal_recurring(recurring_id))
  );

-- As 0025, plus: a group bill paid by the person who ADDED it waits for the
-- others, like a manual expense. Otherwise a member could add a made-up bill,
-- pay it and charge everyone at once. A bill someone else pays still counts
-- at once: two people have then seen it.
create or replace function public.share_approval_on_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_e public.expenses%rowtype;
begin
  select * into v_e from public.expenses e where e.id = new.expense_id;
  if v_e.group_id is not null and v_e.recurring_id is null
     and (v_e.bill_id is null
          or exists (select 1 from public.bills b
                     where b.id = v_e.bill_id and b.user_id = v_e.user_id))   -- 0026
     and new.share_kurus > 0
     and new.user_id <> v_e.user_id
     and new.user_id is distinct from v_e.created_by then
    new.approval := 'pending';
    new.approval_at := now();
  else
    new.approval := 'approved';
    new.approval_at := null;
  end if;
  new.reject_reason := null;
  return new;
end;
$$;

-- ===========================================================================
-- SEC-03: an expense's links never change
-- ===========================================================================
-- Pointing receipt_id at someone else's receipt made it readable; bill_id and
-- recurring_id could block another person's bill or rent (unique keys).
-- As 0025, plus the four link columns. Only for the app's role: deleting a
-- receipt, bill or recurring item sets its link to null as the table owner.

create or replace function public.guard_expense_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if new.user_id <> old.user_id or new.group_id is distinct from old.group_id
     or new.created_by is distinct from old.created_by then
    raise exception 'expense_owner_or_group_cannot_change';
  end if;
  if old.group_id is not null and new.amount_kurus <> old.amount_kurus then
    raise exception 'group_expense_amount_cannot_change';
  end if;
  -- 0026
  if current_user = 'authenticated'
     and (new.receipt_id is distinct from old.receipt_id
          or new.bill_id is distinct from old.bill_id
          or new.recurring_id is distinct from old.recurring_id
          or new.recurring_month is distinct from old.recurring_month) then
    raise exception 'expense_links_cannot_change';
  end if;
  if current_user = 'authenticated'
     and (new.approval is distinct from old.approval
          or new.reject_reason is distinct from old.reject_reason
          or new.approval_at is distinct from old.approval_at) then
    raise exception 'approval_cannot_change';
  end if;
  return new;
end;
$$;

-- ===========================================================================
-- SEC-04: deleting a bill never deletes the payer's expense
-- ===========================================================================
-- A paid bill can't be deleted (undo it first). The foreign key no longer
-- cascades either. SET NULL and not RESTRICT: deleting the account of the
-- person who added the bill must still work, and the payer keeps the expense.

drop policy if exists "bills: creator deletes" on public.bills;
create policy "bills: creator deletes" on public.bills
  for delete to authenticated
  using (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
    and paid_at is null
  );

alter table public.expenses drop constraint if exists expenses_bill_id_fkey;
alter table public.expenses
  add constraint expenses_bill_id_fkey
  foreign key (bill_id) references public.bills (id) on delete set null;

-- ===========================================================================
-- SEC-08: a bill's paid state changes only through the two functions
-- ===========================================================================

-- As 0004, plus: a new bill is unpaid.
drop policy if exists "bills: create" on public.bills;
create policy "bills: create" on public.bills
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (group_id is null or public.is_group_member(group_id))
    and paid_at is null and paid_by is null
  );

-- As 0015, plus: the app can't change paid_at / paid_by itself, and the
-- amount is fixed while the bill is paid (its expense has that amount).
create or replace function public.guard_bill_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if new.user_id <> old.user_id or new.group_id is distinct from old.group_id then
    raise exception 'bill_owner_or_group_cannot_change';
  end if;
  if old.user_id <> auth.uid()
     and (new.type, new.amount_kurus, new.due_date,
          new.company, new.period_month, new.image_path)
         is distinct from (old.type, old.amount_kurus, old.due_date,
                           old.company, old.period_month, old.image_path) then
    raise exception 'only_creator_can_edit_bill';
  end if;
  -- 0026
  if current_user = 'authenticated'
     and (new.paid_at is distinct from old.paid_at
          or new.paid_by is distinct from old.paid_by) then
    raise exception 'bill_paid_state_cannot_change';
  end if;
  if old.paid_at is not null and new.amount_kurus <> old.amount_kurus then
    raise exception 'paid_bill_amount_cannot_change';
  end if;
  if new.paid_by is distinct from old.paid_by
     and new.paid_by is not null
     and new.paid_by <> auth.uid() then
    raise exception 'paid_by_must_be_you';
  end if;
  return new;
end;
$$;

-- As 0011, now security definer: the bill must be my own personal one or one
-- of a group I'm a current member of (the "bills: read" rule).
create or replace function public.mark_bill_paid(p_bill_id uuid, p_title text, p_badge text)
returns uuid
language plpgsql
security definer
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

  -- SEC-15: the group first (a bill's group never changes), then the bill.
  -- The bill lock: two taps (or two members) can't both insert an expense.
  perform 1 from public.groups g
  where g.id = (select b.group_id from public.bills b where b.id = p_bill_id)
  for update;
  select * into v_bill from public.bills b where b.id = p_bill_id for update;
  if not found
     or (v_bill.group_id is null and v_bill.user_id <> v_uid)
     or (v_bill.group_id is not null and not public.is_group_member(v_bill.group_id)) then
    raise exception 'bill_not_found';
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

  if v_bill.group_id is null then
    insert into public.expenses (user_id, title, amount_kurus, category_id, spent_at, badge, source, bill_id)
    values (v_uid, p_title, v_bill.amount_kurus, v_category, now(), p_badge, 'manual', p_bill_id)
    returning id into v_expense_id;
  else
    -- Paid by the caller, split equally between the current members.
    v_expense_id := public.create_group_expense(
      v_bill.group_id, p_title, v_bill.amount_kurus, v_category, now(), null,
      p_badge, 'manual', null, p_bill_id);
  end if;

  return v_expense_id;
end;
$$;

-- As 0011, now security definer with the same check.
create or replace function public.undo_bill_paid(p_bill_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_bill public.bills%rowtype;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  perform 1 from public.groups g
  where g.id = (select b.group_id from public.bills b where b.id = p_bill_id)
  for update;
  select * into v_bill from public.bills b where b.id = p_bill_id for update;
  if not found
     or (v_bill.group_id is null and v_bill.user_id <> v_uid)
     or (v_bill.group_id is not null and not public.is_group_member(v_bill.group_id)) then
    raise exception 'bill_not_found';
  end if;
  if v_bill.paid_at is null then
    return;  -- not paid: nothing to undo
  end if;

  -- A group bill's expense belongs to whoever paid it.
  if v_bill.group_id is not null and v_bill.paid_by is distinct from v_uid then
    raise exception 'only_payer_can_undo';
  end if;

  delete from public.expenses where bill_id = p_bill_id;

  update public.bills
  set paid_at = null, paid_by = null
  where id = p_bill_id;
end;
$$;

-- ===========================================================================
-- SEC-17: no direct delete of a bill's or a recurring item's expense
-- ===========================================================================

drop policy if exists "expenses: payer or creator deletes" on public.expenses;
create policy "expenses: payer or creator deletes" on public.expenses
  for delete to authenticated
  using (
    (user_id = (select auth.uid()) or created_by = (select auth.uid()))
    and (group_id is null or public.is_group_member(group_id))
    and bill_id is null and recurring_id is null
  );

-- ===========================================================================
-- SEC-07 + SEC-21.1: receipts and their items
-- ===========================================================================
-- The ledger lines of a shared receipt are worked out from its items, so its
-- owner could change lines others had approved or paid. Items are written only
-- by save_receipt, delete_expense, delete_category and reset_personal_data.
-- Deleting the receipt would delete its items too, so that goes as well.

drop policy if exists "receipt_items: create on own receipt" on public.receipt_items;
drop policy if exists "receipt_items: update on own receipt" on public.receipt_items;
drop policy if exists "receipt_items: delete on own receipt" on public.receipt_items;
drop policy if exists "receipts: delete own" on public.receipts;

-- The app only ever corrects the printed date (ReceiptRepository.save); the
-- photo, total, discount and label are fixed. Same way as groups.name (0004).
revoke update on public.receipts from anon, authenticated;
grant update (purchased_at) on public.receipts to authenticated;

-- Photo paths: the owner's folder, and never "..".
alter table public.receipts drop constraint if exists receipts_image_in_own_folder;
alter table public.receipts
  add constraint receipts_image_in_own_folder check (
    image_path is null
    or (image_path like user_id::text || '/%' and image_path not like '%..%')
  );

alter table public.bills drop constraint if exists bills_image_in_own_folder;
alter table public.bills
  add constraint bills_image_in_own_folder check (
    image_path is null
    or (image_path like user_id::text || '/%' and image_path not like '%..%')
  );

-- As 0005, plus no "..".
drop policy if exists "receipts bucket: owner uploads" on storage.objects;
create policy "receipts bucket: owner uploads" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and name not like '%..%'
  );

drop policy if exists "receipts bucket: owner replaces" on storage.objects;
create policy "receipts bucket: owner replaces" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and name not like '%..%'
  );

-- The body of 0023, now security definer (changes marked "0026"). Without
-- RLS, "saved before" must look at the caller's own receipts only.
create or replace function public.save_receipt(
  p_id             uuid,
  p_merchant       text,
  p_badge          text,
  p_purchased_at   timestamptz,
  p_total_kurus    bigint,
  p_discount_kurus bigint,
  p_image_path     text,
  p_ai_model       text,
  p_items          jsonb,
  p_group_id       uuid default null,
  p_shared_label   text default null,
  p_paid_by        uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid            uuid := auth.uid();
  v_item           jsonb;
  v_amount         bigint;
  v_shared         boolean;
  v_category       uuid;
  v_items_total    bigint;
  v_mine_total     bigint;
  v_shared_total   bigint;
  v_discount       bigint;
  v_mine_discount  bigint;
  v_shared_discount bigint;
  v_paid           bigint;
  v_mine_top       bigint := -1;
  v_mine_category  uuid;
  v_shared_top     bigint := -1;
  v_shared_category uuid;
  v_spent_at       timestamptz := coalesce(p_purchased_at, now());
  v_expense_id     uuid;
  v_group_expense  uuid;
  -- "Kişi…" (custom split) only:
  v_custom         boolean;
  v_members        uuid[];          -- the group's current members
  v_with           uuid[];          -- one item's people
  v_user           uuid;
  v_n              bigint;
  v_sides          jsonb := '{}';   -- user id → item side (rule b)
  v_group_amount   bigint;
  v_shares         jsonb := '{}';   -- user id → share (rule c)
  v_given          bigint := 0;
  -- 0023: who paid (null = the caller).
  v_payer          uuid := coalesce(p_paid_by, auth.uid());
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- Saved before. 0026: the caller's own receipts only (no RLS here);
  -- someone else's id fails on the primary key below.
  if exists (select 1 from public.receipts r where r.id = p_id and r.user_id = v_uid) then
    select e.id into v_expense_id
    from public.expenses e
    where e.receipt_id = p_id
    order by (e.group_id is null) desc   -- the personal one first
    limit 1;
    return v_expense_id;
  end if;

  if nullif(btrim(p_merchant), '') is null then
    raise exception 'merchant_missing';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'receipt_has_no_items';
  end if;
  if coalesce(p_discount_kurus, 0) < 0 then
    raise exception 'discount_negative';
  end if;
  if p_image_path is not null
     and (split_part(p_image_path, '/', 1) <> v_uid::text
          or p_image_path like '%..%') then   -- 0026
    raise exception 'image_not_in_own_folder';
  end if;

  select
    coalesce(sum((e ->> 'total_kurus')::bigint), 0),
    coalesce(sum((e ->> 'total_kurus')::bigint)
             filter (where not coalesce((e ->> 'is_shared')::boolean, false)), 0),
    coalesce(sum((e ->> 'total_kurus')::bigint)
             filter (where coalesce((e ->> 'is_shared')::boolean, false)), 0),
    coalesce(bool_or(jsonb_typeof(e -> 'shared_with') = 'array'), false)
  into v_items_total, v_mine_total, v_shared_total, v_custom
  from jsonb_array_elements(p_items) e;

  -- 0023: another member paid. Every item goes into ONE group expense paid
  -- by them; a "Ben" item is the payer's own (shared_with = [payer]), so
  -- the per-person path (rules b, c) works out everyone's share.
  if v_payer <> v_uid then
    if p_group_id is null then
      raise exception 'payer_needs_group';
    end if;
    v_shared_total := v_items_total;
    v_mine_total := 0;
    v_custom := true;
  end if;

  if v_shared_total > 0 and p_group_id is null then
    raise exception 'shared_items_need_group';
  end if;
  if (v_shared_total > 0 or v_custom) and not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;

  if v_custom then
    select array_agg(m.user_id order by m.user_id) into v_members
    from public.group_members m
    where m.group_id = p_group_id and m.left_at is null;
    if not v_payer = any (v_members) then
      raise exception 'payer_not_in_group';
    end if;
  end if;

  v_discount := least(coalesce(p_discount_kurus, 0), v_items_total);
  v_paid := v_items_total - v_discount;
  if v_paid <= 0 then
    raise exception 'receipt_total_zero';
  end if;

  -- Rule a: the discount between Ben and the group (0011).
  v_mine_discount := v_discount * v_mine_total / v_items_total;      -- integer division
  v_shared_discount := v_discount * v_shared_total / v_items_total;
  if v_mine_total >= v_shared_total then
    v_mine_discount := v_discount - v_shared_discount;
  else
    v_shared_discount := v_discount - v_mine_discount;
  end if;

  insert into public.receipts
    (id, user_id, merchant_name, purchased_at, total_kurus, discount_kurus, image_path, ai_model,
     shared_label)
  values
    (p_id, v_uid, btrim(p_merchant), v_spent_at,
     coalesce(nullif(p_total_kurus, 0), v_paid), v_discount, p_image_path, p_ai_model,
     -- 0022: the "Ortak kısım adı" (only with Ortak items).
     case when v_shared_total > 0 then nullif(btrim(p_shared_label), '') end);

  for v_item in select jsonb_array_elements(p_items)
  loop
    if nullif(btrim(v_item ->> 'name'), '') is null then
      raise exception 'item_name_missing';
    end if;

    select c.id into v_category
    from public.categories c
    where c.key = v_item ->> 'category_key' and c.user_id is null;
    if v_category is null then
      raise exception 'unknown_category: %', v_item ->> 'category_key';
    end if;

    v_amount := (v_item ->> 'total_kurus')::bigint;
    v_shared := coalesce((v_item ->> 'is_shared')::boolean, false);
    v_with := null;

    if v_payer <> v_uid and not v_shared
       and jsonb_typeof(v_item -> 'shared_with') is distinct from 'array' then
      -- 0023: the payer's own item.
      v_shared := true;
      v_with := array[v_payer];
    elsif jsonb_typeof(v_item -> 'shared_with') = 'array' then
      if not v_shared then
        raise exception 'shared_with_needs_shared';
      end if;
      select array_agg(distinct x::uuid order by x::uuid) into v_with
      from jsonb_array_elements_text(v_item -> 'shared_with') x;
      if v_with is null then
        raise exception 'shared_with_empty';
      end if;
      if not v_with <@ v_members then
        raise exception 'member_not_in_group';
      end if;
    elsif v_custom and v_shared then
      v_with := v_members;   -- an "Ortak" item: everyone
    end if;

    insert into public.receipt_items
      (receipt_id, position, name, normalized_name, quantity, total_kurus,
       category_id, is_shared, shared_with)
    values
      (p_id,
       (v_item ->> 'position')::smallint,
       btrim(v_item ->> 'name'),
       nullif(btrim(v_item ->> 'normalized_name'), ''),
       (v_item ->> 'quantity')::numeric,
       v_amount,
       v_category,
       v_shared,
       v_with);

    -- Rule b: this item's part of each person's side.
    if v_with is not null then
      v_n := cardinality(v_with);
      foreach v_user in array v_with loop
        v_sides := jsonb_set(v_sides, array[v_user::text],
          to_jsonb(coalesce((v_sides ->> v_user::text)::bigint, 0) + v_amount / v_n));
      end loop;
      v_sides := jsonb_set(v_sides, array[v_payer::text],
        to_jsonb(coalesce((v_sides ->> v_payer::text)::bigint, 0) + v_amount % v_n));
    end if;

    -- Strictly greater: on a tie the earlier item keeps it.
    if v_shared then
      if v_amount > v_shared_top then
        v_shared_top := v_amount;
        v_shared_category := v_category;
      end if;
    elsif v_amount > v_mine_top then
      v_mine_top := v_amount;
      v_mine_category := v_category;
    end if;
  end loop;

  if v_mine_total - v_mine_discount > 0 then
    insert into public.expenses
      (user_id, title, amount_kurus, category_id, spent_at, badge, source, receipt_id)
    values
      (v_uid, btrim(p_merchant), v_mine_total - v_mine_discount, v_mine_category,
       v_spent_at, nullif(btrim(p_badge), ''), 'receipt', p_id)
    returning id into v_expense_id;
  end if;

  v_group_amount := v_shared_total - v_shared_discount;
  if v_group_amount > 0 and not v_custom then
    -- 0011: split equally by add_group_expense.
    v_group_expense := public.add_group_expense(
      p_group_id,
      btrim(p_merchant),
      v_group_amount,
      v_shared_category,
      p_spent_at   => v_spent_at,
      p_badge      => nullif(btrim(p_badge), ''),
      p_source     => 'receipt',
      p_receipt_id => p_id
    );
  elsif v_group_amount > 0 then
    -- Rule c: the group amount over the sides, leftover to the payer.
    select coalesce(jsonb_object_agg(s.key,
             v_group_amount * (s.value #>> '{}')::bigint / v_shared_total), '{}')
    into v_shares
    from jsonb_each(v_sides) s;
    select coalesce(sum((s.value #>> '{}')::bigint), 0) into v_given
    from jsonb_each(v_shares) s;
    v_shares := jsonb_set(v_shares, array[v_payer::text],
      to_jsonb(coalesce((v_shares ->> v_payer::text)::bigint, 0)
               + v_group_amount - v_given));

    v_group_expense := public.add_group_expense_shares(
      p_group_id,
      btrim(p_merchant),
      v_group_amount,
      v_shared_category,
      v_shares,
      p_spent_at   => v_spent_at,
      p_badge      => nullif(btrim(p_badge), ''),
      p_source     => 'receipt',
      p_receipt_id => p_id,
      p_paid_by    => v_payer
    );
  end if;

  return coalesce(v_expense_id, v_group_expense);
end;
$$;

-- The body of 0023, now security definer (changes marked "0026"): only an
-- expense the caller can read is found, as RLS did. The receipt's other side
-- is now counted even in a group the caller has left, so its items are kept.
create or replace function public.delete_expense(p_expense_id uuid)
returns text
language plpgsql
security definer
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

  -- 0026: only an expense the caller can read is found (no RLS here).
  select * into v_e from public.expenses e
  where e.id = p_expense_id and public.can_read_expense(e.id);
  if not found then
    raise exception 'expense_not_found';
  end if;
  if v_e.user_id <> v_uid and v_e.created_by is distinct from v_uid then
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

-- ===========================================================================
-- SEC-15: lock the group before checking membership
-- ===========================================================================
-- create_group_expense, mark_bill_paid and undo_bill_paid (above) do too.

-- The body of 0023; only the lock moved up.
create or replace function public.add_group_expense_shares(
  p_group_id     uuid,
  p_title        text,
  p_amount_kurus bigint,
  p_category_id  uuid,
  p_shares       jsonb,
  p_spent_at     timestamptz default now(),
  p_note         text default null,
  p_badge        text default null,
  p_source       public.expense_source default 'manual',
  p_receipt_id   uuid default null,
  p_paid_by      uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid        uuid := auth.uid();
  v_payer      uuid := coalesce(p_paid_by, auth.uid());
  v_expense_id uuid;
  v_sum        bigint;
begin
  -- 0026: lock the group first, so nobody joins or leaves while we check.
  perform 1 from public.groups g where g.id = p_group_id for update;

  if not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;
  if p_amount_kurus is null or p_amount_kurus <= 0 then
    raise exception 'amount_must_be_positive';
  end if;
  if p_shares is null or jsonb_typeof(p_shares) <> 'object' then
    raise exception 'shares_missing';
  end if;

  -- This function skips RLS, so check every linked row by hand.
  if not exists (
    select 1 from public.categories c
    where c.id = p_category_id and (c.user_id is null or c.user_id = v_uid)
  ) then
    raise exception 'invalid_category';
  end if;
  if p_receipt_id is not null and not exists (
    select 1 from public.receipts r where r.id = p_receipt_id and r.user_id = v_uid
  ) then
    raise exception 'invalid_receipt';
  end if;

  if not exists (
    select 1 from public.group_members m
    where m.group_id = p_group_id and m.user_id = v_payer and m.left_at is null
  ) then
    raise exception 'payer_not_in_group';
  end if;

  if exists (
    select 1 from jsonb_each(p_shares) s
    where jsonb_typeof(s.value) <> 'number'
       or (s.value #>> '{}')::numeric < 0
       or (s.value #>> '{}')::numeric <> trunc((s.value #>> '{}')::numeric)
  ) then
    raise exception 'share_invalid';
  end if;
  if exists (
    select 1 from jsonb_object_keys(p_shares) k
    where not exists (
      select 1 from public.group_members m
      where m.group_id = p_group_id
        and m.user_id::text = k
        and m.left_at is null
    )
  ) then
    raise exception 'member_not_in_group';
  end if;

  select coalesce(sum((s.value #>> '{}')::bigint), 0) into v_sum
  from jsonb_each(p_shares) s;
  if v_sum <> p_amount_kurus then
    raise exception 'shares_must_sum_to_amount';
  end if;

  insert into public.expenses (
    user_id, created_by, group_id, title, amount_kurus, category_id, spent_at,
    note, badge, source, receipt_id
  )
  values (
    v_payer, v_uid, p_group_id, p_title, p_amount_kurus, p_category_id, p_spent_at,
    p_note, p_badge, p_source, p_receipt_id
  )
  returning id into v_expense_id;

  insert into public.expense_shares (expense_id, user_id, share_kurus)
  select v_expense_id,
         m.user_id,
         coalesce((p_shares ->> m.user_id::text)::bigint, 0)
  from public.group_members m
  where m.group_id = p_group_id and m.left_at is null;

  return v_expense_id;
end;
$$;

-- As 0003, plus the lock first, and SEC-13: the invite code changes, so the
-- removed person can't come straight back with the old one.
create or replace function public.remove_member(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform 1 from public.groups g where g.id = p_group_id for update;

  if not public.is_group_owner(p_group_id) then
    raise exception 'only_owner_can_remove';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'use_leave_group';
  end if;

  update public.group_members
  set left_at = now()
  where group_id = p_group_id and user_id = p_user_id and left_at is null;

  if not found then
    raise exception 'not_a_member';
  end if;

  update public.groups
  set invite_code = public.generate_invite_code()   -- 0026
  where id = p_group_id;
end;
$$;

-- The bodies of 0022, plus the group lock that set_line_paid() takes: an
-- amount can't change while the creditor is marking the line paid.
create or replace function public.save_ledger_entry(
  p_id             uuid,
  p_group_id       uuid,
  p_other          uuid,
  p_i_am_creditor  boolean,
  p_amount_kurus   bigint,
  p_note           text,
  p_entry_date     date
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me    uuid := auth.uid();
  v_entry public.ledger_entries%rowtype;
  v_id    uuid;
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  perform 1 from public.groups g where g.id = p_group_id for update;   -- 0026
  if not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;
  if p_other is null or p_other = v_me or not exists (
    select 1 from public.group_members m
    where m.group_id = p_group_id and m.user_id = p_other and m.left_at is null
  ) then
    raise exception 'member_not_in_group';
  end if;
  if p_amount_kurus is null or p_amount_kurus <= 0 then
    raise exception 'invalid_amount';
  end if;
  if p_entry_date is null then
    raise exception 'invalid_date';
  end if;

  if p_id is null then
    insert into public.ledger_entries
      (group_id, created_by, creditor_id, debtor_id, amount_kurus, note, entry_date)
    values
      (p_group_id, v_me,
       case when p_i_am_creditor then v_me else p_other end,
       case when p_i_am_creditor then p_other else v_me end,
       p_amount_kurus, nullif(btrim(p_note), ''), p_entry_date)
    returning id into v_id;
    return v_id;
  end if;

  select * into v_entry from public.ledger_entries le
  where le.id = p_id and le.group_id = p_group_id
  for update;
  if not found then
    raise exception 'entry_not_found';
  end if;
  if v_entry.created_by <> v_me then
    raise exception 'not_entry_creator';
  end if;
  if exists (select 1 from public.settlements st where st.ledger_entry_id = p_id) then
    raise exception 'line_paid';
  end if;

  update public.ledger_entries
  set creditor_id  = case when p_i_am_creditor then v_me else p_other end,
      debtor_id    = case when p_i_am_creditor then p_other else v_me end,
      amount_kurus = p_amount_kurus,
      note         = nullif(btrim(p_note), ''),
      entry_date   = p_entry_date
  where id = p_id;
  return p_id;
end;
$$;

create or replace function public.delete_ledger_entry(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me    uuid := auth.uid();
  v_entry public.ledger_entries%rowtype;
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  -- 0026: the group first (an entry's group never changes), then the entry.
  perform 1 from public.groups g
  where g.id = (select le.group_id from public.ledger_entries le where le.id = p_id)
  for update;
  select * into v_entry from public.ledger_entries le where le.id = p_id for update;
  if not found or not public.is_group_member(v_entry.group_id) then
    raise exception 'entry_not_found';
  end if;
  if v_entry.created_by <> v_me then
    raise exception 'not_entry_creator';
  end if;
  if exists (select 1 from public.settlements st where st.ledger_entry_id = p_id) then
    raise exception 'line_paid';
  end if;
  delete from public.ledger_entries where id = p_id;
end;
$$;

-- ===========================================================================
-- SEC-13: a group is never deleted directly
-- ===========================================================================
-- The owner could delete all debts with it. A group closes when its last
-- member leaves (leave_group), which needs a balance of 0.

drop policy if exists "groups: owner deletes" on public.groups;

-- ===========================================================================
-- SEC-14: shopping list items keep their group and who added them
-- ===========================================================================

create or replace function public.guard_shopping_item_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if new.group_id <> old.group_id or new.added_by <> old.added_by then
    raise exception 'shopping_item_owner_cannot_change';
  end if;
  return new;
end;
$$;

revoke execute on function public.guard_shopping_item_update()
  from public, anon, authenticated;

drop trigger if exists guard_shopping_item_update on public.shopping_list_items;
create trigger guard_shopping_item_update before update on public.shopping_list_items
  for each row execute function public.guard_shopping_item_update();

-- ===========================================================================
-- SEC-05 + SEC-21.2: a scan is counted BEFORE the model is asked
-- ===========================================================================
-- scan-receipt calls claim_receipt_scan() (counts and reserves), then the
-- model, then finish_receipt_scan(). Parallel requests wait for each other at
-- the lock, so they can't all see "29 today". A scan that crashes stays
-- 'pending' and still counts.

drop policy if exists "receipt_scans: create own" on public.receipt_scans;

alter table public.receipt_scans drop constraint if exists receipt_scans_status_check;
alter table public.receipt_scans
  add constraint receipt_scans_status_check
  check (status in ('pending', 'ok', 'unreadable', 'not_receipt', 'failed'));

-- Returns the new row's id, or raises 'scan_daily_limit'. p_limit comes from
-- the Edge Function (SCAN_DAILY_LIMIT). Someone calling this directly with a
-- bigger limit only uses up their own scans; 200 bounds the rows they can add.
create or replace function public.claim_receipt_scan(
  p_image_path text,
  p_model      text,
  p_limit      integer default 30
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_id  bigint;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;
  if p_image_path is null or p_image_path not like v_uid::text || '/%'
     or p_image_path like '%..%' or char_length(p_image_path) > 200 then
    raise exception 'image_not_in_own_folder';
  end if;

  perform pg_advisory_xact_lock(hashtext('receipt_scans:' || v_uid::text));

  if public.receipt_scans_today() >= least(coalesce(p_limit, 30), 200) then
    raise exception 'scan_daily_limit';
  end if;

  insert into public.receipt_scans (user_id, image_path, model, status)
  values (v_uid, p_image_path, left(p_model, 100), 'pending')
  returning id into v_id;
  return v_id;
end;
$$;

-- Writes a claimed scan's result, once, only for its owner. It never changes
-- how many scans are counted.
create or replace function public.finish_receipt_scan(
  p_id            bigint,
  p_status        text,
  p_duration_ms   integer,
  p_input_tokens  integer default null,
  p_output_tokens integer default null,
  p_error         text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_signed_in';
  end if;

  update public.receipt_scans s
  set status        = p_status,
      duration_ms   = p_duration_ms,
      input_tokens  = p_input_tokens,
      output_tokens = p_output_tokens,
      error         = left(p_error, 200)
  where s.id = p_id and s.user_id = auth.uid() and s.status = 'pending';
  if not found then
    raise exception 'scan_not_found';
  end if;
end;
$$;

revoke execute on function
  public.claim_receipt_scan(text, text, integer),
  public.finish_receipt_scan(bigint, text, integer, integer, integer, text)
from public, anon;
grant execute on function
  public.claim_receipt_scan(text, text, integer),
  public.finish_receipt_scan(bigint, text, integer, integer, integer, text)
to authenticated;

-- ===========================================================================
-- SEC-09: a saved AI report is never refunded
-- ===========================================================================
-- "Did it work?" was read from ai_insights, which a data reset empties. The
-- run itself remembers it now.

alter table public.ai_report_runs
  add column if not exists saved_at timestamptz;

-- As 0018, but a run with saved_at is never picked. (Two reports at once: if
-- one is saved and the other fails, exactly one run is refunded.)
create or replace function public.refund_ai_report_run(p_month date)
returns boolean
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

  perform pg_advisory_xact_lock(hashtext('ai_report_runs:' || v_uid::text));

  update public.ai_report_runs
  set refunded_at = now()
  where id = (
    select r.id
    from public.ai_report_runs r
    where r.user_id = v_uid and r.month = p_month
      and r.refunded_at is null and r.saved_at is null
      and r.created_at >= now() - interval '10 minutes'
    order by r.created_at desc
    limit 1
  );
  return found;
end;
$$;

-- As 0018, plus the lock shared with claim and refund, and the run is marked
-- saved: one claim saves one report.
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

  perform pg_advisory_xact_lock(hashtext('ai_report_runs:' || v_uid::text));

  update public.ai_report_runs
  set saved_at = now()
  where id = (
    select r.id
    from public.ai_report_runs r
    where r.user_id = v_uid and r.month = p_month
      and r.refunded_at is null and r.saved_at is null
      and r.created_at >= now() - interval '10 minutes'
    order by r.created_at desc
    limit 1
  );
  if not found then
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

-- ===========================================================================
-- SEC-21.3: valid_reminder_times() isn't for signed-out callers
-- ===========================================================================
-- "authenticated" keeps it: the CHECK on profiles runs it as the user who
-- saves their settings.

revoke execute on function public.valid_reminder_times(smallint[]) from public, anon;
grant execute on function public.valid_reminder_times(smallint[]) to authenticated, service_role;

commit;
