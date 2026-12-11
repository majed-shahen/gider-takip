-- 0011_groups_app_flow.sql
-- Shared house (phase 3): what the app flows need beyond 0003/0004.
--   1. group_member_profiles(): also returns members who LEFT (with
--      left_at), so a removed member who still owes money keeps a name in
--      "Hesaplaşma" (group_balances keeps them so a group sums to 0).
--   2. leave_group(): refused while the caller's balance isn't 0
--      ('settle_before_leaving'), so nobody walks away with an open debt.
--   3. settlements insert policy: the other person may be a member who
--      left, so a removed member's debt can still be marked paid. (0004
--      wanted both to be current members.)
--   4. save_receipt(): new last parameter p_group_id. "Ortak" items become
--      a group expense (add_group_expense) in the SAME transaction as the
--      receipt, its items and the personal expense (database.md decision 2).
--   5. mark_bill_paid(): a group bill creates a group expense (paid by the
--      caller, split equally) instead of raising 'group_bills_later'.
--   6. undo_bill_paid(): a group bill can only be undone by whoever paid it
--      (only they can delete its expense, RLS), else 'only_payer_can_undo'.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. group_member_profiles(): current AND former members
-- ---------------------------------------------------------------------------
-- The return type changes (new left_at column), so drop + create.

drop function public.group_member_profiles(uuid);

-- Display names of the members of the caller's groups: current members
-- (left_at null) and members who left (left_at set). Only for groups the
-- caller is a CURRENT member of. profiles itself stays owner-only; this
-- returns only id + display_name, never income.
create function public.group_member_profiles(p_group_id uuid default null)
returns table (
  group_id     uuid,
  user_id      uuid,
  display_name text,
  role         public.group_role,
  left_at      timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select m.group_id, p.id, p.display_name, m.role, m.left_at
  from public.group_members m
  join public.profiles p on p.id = m.user_id
  where public.is_group_member(m.group_id)
    and (p_group_id is null or m.group_id = p_group_id)
  order by m.group_id, m.joined_at;
$$;

revoke execute on function public.group_member_profiles(uuid)
from public, anon, authenticated;
grant execute on function public.group_member_profiles(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. leave_group(): settle first
-- ---------------------------------------------------------------------------
-- Same as 0003, plus the balance check. Security definer: group_balances is
-- read with the function owner's rights, so the check sees every row.

create or replace function public.leave_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid := auth.uid();
  v_role      public.group_role;
  v_net       bigint;
  v_new_owner uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- Lock the group: no new expense or settlement while we check and leave.
  perform 1 from public.groups g where g.id = p_group_id for update;

  select m.role into v_role
  from public.group_members m
  where m.group_id = p_group_id and m.user_id = v_uid and m.left_at is null;

  if v_role is null then
    raise exception 'not_a_member';
  end if;

  select gb.net_kurus into v_net
  from public.group_balances gb
  where gb.group_id = p_group_id and gb.user_id = v_uid;

  if coalesce(v_net, 0) <> 0 then
    raise exception 'settle_before_leaving';
  end if;

  update public.group_members
  set left_at = now(), role = 'member'
  where group_id = p_group_id and user_id = v_uid;

  if v_role = 'owner' then
    select m.user_id into v_new_owner
    from public.group_members m
    where m.group_id = p_group_id and m.left_at is null
    order by m.joined_at, m.user_id   -- user_id only breaks exact ties
    limit 1;

    if v_new_owner is not null then
      update public.group_members
      set role = 'owner'
      where group_id = p_group_id and user_id = v_new_owner;
    else
      update public.groups set closed_at = now() where id = p_group_id;
    end if;
  end if;
end;
$$;

-- (Grants are kept: create or replace doesn't change them.)

-- ---------------------------------------------------------------------------
-- 3. settlements: the other person may have left
-- ---------------------------------------------------------------------------
-- The caller must be a current member and the payer or the receiver; the
-- other person must be (or have been) a member of the group. Reading
-- group_members directly is fine: its own policy reads no other table.

drop policy "settlements: payer or receiver creates" on public.settlements;

create policy "settlements: payer or receiver creates" on public.settlements
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and (from_user_id = (select auth.uid()) or to_user_id = (select auth.uid()))
    and public.is_group_member(group_id)
    and exists (select 1 from public.group_members m
                where m.group_id = settlements.group_id
                  and m.user_id = from_user_id)
    and exists (select 1 from public.group_members m
                where m.group_id = settlements.group_id
                  and m.user_id = to_user_id)
  );

-- ---------------------------------------------------------------------------
-- 4. save_receipt(): with "Ortak" items
-- ---------------------------------------------------------------------------
-- A new parameter means a new signature, so drop the 0010 one first. The
-- app's old call (9 arguments) still works: p_group_id defaults to null.

drop function public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb);

-- Saves a reviewed receipt: the receipt, its items, and
--   * a personal expense for the "Ben" items (skipped if ₺0), and
--   * a group expense in p_group_id for the "Ortak" items (skipped if ₺0),
--     split equally by add_group_expense (paid by the caller),
-- all in one transaction. Returns the personal expense id, or the group
-- expense id when every item is "Ortak".
--
-- The receipt-wide discount is split between the two sides in proportion
-- to their item totals (rounded down); the leftover kuruş (0 or 1) goes to
-- the side with the larger total, "Ben" on a tie. The app's splitReceipt
-- uses the same rule. Each side's expense: amount = side items − side
-- discount, category = the side's most expensive item (ties: the earlier
-- item), title = merchant, spent_at = purchase time, source 'receipt'.
--
-- Rejected: "Ortak" items without p_group_id ('shared_items_need_group'),
-- a group the caller isn't in ('not_a_member'), plus the 0010 checks.
-- Calling it again with the same p_id returns the same expense id and
-- changes nothing (a retry after a lost answer is safe).
create function public.save_receipt(
  p_id             uuid,
  p_merchant       text,
  p_badge          text,
  p_purchased_at   timestamptz,
  p_total_kurus    bigint,
  p_discount_kurus bigint,
  p_image_path     text,
  p_ai_model       text,
  p_items          jsonb,
  p_group_id       uuid default null
)
returns uuid
language plpgsql
security invoker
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
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- Saved before (RLS: only the caller's own receipts are visible).
  if exists (select 1 from public.receipts r where r.id = p_id) then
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
  -- The Storage policies already keep uploads in the owner's folder; this
  -- stops a receipt from pointing at someone else's photo.
  if p_image_path is not null and split_part(p_image_path, '/', 1) <> v_uid::text then
    raise exception 'image_not_in_own_folder';
  end if;

  select
    coalesce(sum((e ->> 'total_kurus')::bigint), 0),
    coalesce(sum((e ->> 'total_kurus')::bigint)
             filter (where not coalesce((e ->> 'is_shared')::boolean, false)), 0),
    coalesce(sum((e ->> 'total_kurus')::bigint)
             filter (where coalesce((e ->> 'is_shared')::boolean, false)), 0)
  into v_items_total, v_mine_total, v_shared_total
  from jsonb_array_elements(p_items) e;

  if v_shared_total > 0 and p_group_id is null then
    raise exception 'shared_items_need_group';
  end if;
  if v_shared_total > 0 and not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;

  v_discount := least(coalesce(p_discount_kurus, 0), v_items_total);
  v_paid := v_items_total - v_discount;
  if v_paid <= 0 then
    raise exception 'receipt_total_zero';
  end if;

  -- Split the discount between the two sides (see the comment above).
  v_mine_discount := v_discount * v_mine_total / v_items_total;      -- integer division
  v_shared_discount := v_discount * v_shared_total / v_items_total;
  if v_mine_total >= v_shared_total then
    v_mine_discount := v_discount - v_shared_discount;
  else
    v_shared_discount := v_discount - v_mine_discount;
  end if;

  insert into public.receipts
    (id, user_id, merchant_name, purchased_at, total_kurus, discount_kurus, image_path, ai_model)
  values
    (p_id, v_uid, btrim(p_merchant), v_spent_at,
     coalesce(nullif(p_total_kurus, 0), v_paid), v_discount, p_image_path, p_ai_model);

  for v_item in select jsonb_array_elements(p_items)
  loop
    if nullif(btrim(v_item ->> 'name'), '') is null then
      raise exception 'item_name_missing';
    end if;

    -- Built-in categories only (custom ones come later).
    select c.id into v_category
    from public.categories c
    where c.key = v_item ->> 'category_key' and c.user_id is null;
    if v_category is null then
      raise exception 'unknown_category: %', v_item ->> 'category_key';
    end if;

    v_amount := (v_item ->> 'total_kurus')::bigint;
    v_shared := coalesce((v_item ->> 'is_shared')::boolean, false);
    insert into public.receipt_items
      (receipt_id, position, name, normalized_name, quantity, total_kurus, category_id, is_shared)
    values
      (p_id,
       (v_item ->> 'position')::smallint,
       btrim(v_item ->> 'name'),
       nullif(btrim(v_item ->> 'normalized_name'), ''),
       (v_item ->> 'quantity')::numeric,
       v_amount,
       v_category,
       v_shared);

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

  if v_shared_total - v_shared_discount > 0 then
    -- Security definer; checks membership, the category and that the
    -- receipt (inserted above, same transaction) belongs to the caller.
    v_group_expense := public.add_group_expense(
      p_group_id,
      btrim(p_merchant),
      v_shared_total - v_shared_discount,
      v_shared_category,
      p_spent_at   => v_spent_at,
      p_badge      => nullif(btrim(p_badge), ''),
      p_source     => 'receipt',
      p_receipt_id => p_id
    );
  end if;

  return coalesce(v_expense_id, v_group_expense);
end;
$$;

revoke execute on function
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid)
from public, anon;
grant execute on function
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid)
to authenticated;

-- ---------------------------------------------------------------------------
-- 5. mark_bill_paid(): group bills too
-- ---------------------------------------------------------------------------
-- Same signature as 0009 (create or replace keeps the grants).

create or replace function public.mark_bill_paid(p_bill_id uuid, p_title text, p_badge text)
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
  -- taps (or two members) at the same time can't both insert an expense.
  select * into v_bill from public.bills where id = p_bill_id for update;
  if not found then
    raise exception 'bill_not_found';
  end if;

  -- Already paid: return its expense.
  select e.id into v_expense_id from public.expenses e where e.bill_id = p_bill_id;
  if v_expense_id is not null then
    return v_expense_id;
  end if;

  select c.id into v_category from public.categories c where c.key = 'fatura';

  -- RLS + guard_bill_update: any member may set the paid fields of a group
  -- bill, and paid_by can only be the caller.
  update public.bills
  set paid_at = now(), paid_by = v_uid
  where id = p_bill_id;

  if v_bill.group_id is null then
    insert into public.expenses (user_id, title, amount_kurus, category_id, spent_at, badge, source, bill_id)
    values (v_uid, p_title, v_bill.amount_kurus, v_category, now(), p_badge, 'manual', p_bill_id)
    returning id into v_expense_id;
  else
    -- Paid by the caller, split equally between the current members.
    v_expense_id := public.add_group_expense(
      v_bill.group_id,
      p_title,
      v_bill.amount_kurus,
      v_category,
      p_badge   => p_badge,
      p_bill_id => p_bill_id
    );
  end if;

  return v_expense_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. undo_bill_paid(): group bills only by the payer
-- ---------------------------------------------------------------------------

create or replace function public.undo_bill_paid(p_bill_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_bill public.bills%rowtype;
begin
  if auth.uid() is null then
    raise exception 'not_signed_in';
  end if;

  select * into v_bill from public.bills where id = p_bill_id for update;
  if not found then
    raise exception 'bill_not_found';
  end if;
  if v_bill.paid_at is null then
    return;  -- not paid: nothing to undo
  end if;

  -- Only the creator may delete a group expense (RLS), and that is whoever
  -- paid. Without this check another member's delete would silently remove
  -- nothing while the bill became unpaid.
  if v_bill.group_id is not null and v_bill.paid_by is distinct from auth.uid() then
    raise exception 'only_payer_can_undo';
  end if;

  delete from public.expenses where bill_id = p_bill_id;

  update public.bills
  set paid_at = null, paid_by = null
  where id = p_bill_id;
end;
$$;

commit;
