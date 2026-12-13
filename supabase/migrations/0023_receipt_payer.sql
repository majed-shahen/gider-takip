-- 0023_receipt_payer.sql
-- Task 44a: "Kim ödedi?" on Tarama Sonucu: a receipt can be paid by another
-- member of the group.
--   1. expenses.created_by: who entered the expense, apart from who paid
--      (user_id). Existing rows: the payer. Inserts must use the caller;
--      the guard trigger keeps it from changing.
--   2. add_group_expense_shares(p_paid_by): the expense may be paid by
--      another current member (new signature: dropped and re-created).
--   3. save_receipt(p_paid_by): with another payer there is no personal
--      expense; every item goes into ONE group expense paid by them (a "Ben"
--      item = the payer's own item, shared_with = [payer]) and the 0019
--      rules (b, c) give every member's share, the leftover kuruş to the
--      payer. The receipt and its photo stay the caller's.
--   4. Delete: the payer or the creator (delete_expense + RLS policy). When
--      the payer deletes, the creator's receipt row and photo stay (only its
--      owner can remove the file); no expense links to it any more.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. expenses.created_by
-- ---------------------------------------------------------------------------

alter table public.expenses
  add column created_by uuid references public.profiles (id) on delete set null
    default auth.uid();

update public.expenses set created_by = user_id where created_by is null;

-- As 0007, plus: created_by is the caller.
drop policy "expenses: create own personal" on public.expenses;
create policy "expenses: create own personal" on public.expenses
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and created_by = (select auth.uid())
    and group_id is null
    and exists (select 1 from public.categories c where c.id = category_id)
    and (receipt_id is null or public.owns_receipt(receipt_id))
    and (bill_id is null or public.is_own_personal_bill(bill_id))
    and (recurring_id is null or public.is_own_personal_recurring(recurring_id))
  );

-- As 0003, plus: created_by never changes.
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
  return new;
end;
$$;

-- The payer or the creator deletes.
drop policy "expenses: creator deletes" on public.expenses;
create policy "expenses: payer or creator deletes" on public.expenses
  for delete to authenticated
  using (
    (user_id = (select auth.uid()) or created_by = (select auth.uid()))
    and (group_id is null or public.is_group_member(group_id))
  );

-- ---------------------------------------------------------------------------
-- 2. add_group_expense_shares(p_paid_by)
-- ---------------------------------------------------------------------------
-- Same as 0019, plus p_paid_by: a current member of the group (null = the
-- caller). The receipt must still be the caller's.

drop function public.add_group_expense_shares(uuid, text, bigint, uuid, jsonb, timestamptz,
                                              text, text, public.expense_source, uuid);

create function public.add_group_expense_shares(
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

  -- Lock the group so nobody joins or leaves while we check.
  perform 1 from public.groups g where g.id = p_group_id for update;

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

revoke execute on function
  public.add_group_expense_shares(uuid, text, bigint, uuid, jsonb, timestamptz,
                                  text, text, public.expense_source, uuid, uuid)
from public, anon;
grant execute on function
  public.add_group_expense_shares(uuid, text, bigint, uuid, jsonb, timestamptz,
                                  text, text, public.expense_source, uuid, uuid)
to authenticated;

-- ---------------------------------------------------------------------------
-- 3. save_receipt(p_paid_by)
-- ---------------------------------------------------------------------------
-- The body of 0022, plus the payer (marked "0023"). Payer = the caller (or
-- null): exactly as before.

drop function public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid, text);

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
  p_group_id       uuid default null,
  p_shared_label   text default null,
  p_paid_by        uuid default null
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
  if p_image_path is not null and split_part(p_image_path, '/', 1) <> v_uid::text then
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
    -- RLS: members see each other's membership rows.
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

revoke execute on function
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid, text, uuid)
  from public, anon;
grant execute on function
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid, text, uuid)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 4. delete_expense(): the payer or the creator
-- ---------------------------------------------------------------------------
-- As 0018; 'not_expense_payer' now means "neither payer nor creator". The
-- receipt clean-up runs only for the receipt's owner (the creator): when the
-- payer deletes, the receipt stays with its photo, linked to no expense.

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

commit;
