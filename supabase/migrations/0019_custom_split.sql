-- 0019_custom_split.sql
-- Task 38: split a shared item / expense between chosen members.
--   1. receipt_items.shared_with: who a shared item is for. Null = the old
--      behaviour (Ben, or Ortak split equally between all members).
--   2. add_group_expense_shares(): a group expense with given per-member
--      shares (Gider Ekle "Kişiye özel", and receipts with "Kişi…" items).
--   3. save_receipt(): with "Kişi…" items the group expense gets
--      per-member shares. Receipts without them take the 0011 path unchanged.
--   4. monthly_category_totals: for such a receipt my category parts come
--      only from the items I'm on. Other expenses: unchanged (0013).
--
-- The rule (the app's customReceiptShares / receiptCategoryParts use the same):
--   a. Ben vs group discount: the 0011 rule, so both expense amounts are the
--      same as before.
--   b. Each shared item of a kuruş with n people: each gets a / n (rounded
--      down), the leftover a mod n goes to the payer. Summed per member =
--      that member's item side; the sides add up to the shared items S.
--   c. The group amount G (S − its discount) is spread over the sides:
--      share = G × side / S, rounded down; the leftover kuruş to the payer.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. receipt_items.shared_with
-- ---------------------------------------------------------------------------
-- Set only on the shared items of a receipt that has a "Kişi…" item: the
-- picked members, or every current member for its "Ortak" items. Old
-- receipts and Ben/Ortak-only receipts keep null.

alter table public.receipt_items
  add column shared_with uuid[];

alter table public.receipt_items
  add constraint receipt_items_shared_with_check
  check (shared_with is null or (is_shared and cardinality(shared_with) > 0));

-- ---------------------------------------------------------------------------
-- 2. add_group_expense_shares()
-- ---------------------------------------------------------------------------
-- Like add_group_expense (0003), but the caller gives every member's share:
-- p_shares = {"<user id>": kurus, ...}. Every key must be a current member,
-- every share ≥ 0 and they must add up to p_amount_kurus. Current members
-- not listed get a 0 row, so every member is part of the expense as before.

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
  p_receipt_id   uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid        uuid := auth.uid();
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
    user_id, group_id, title, amount_kurus, category_id, spent_at, note,
    badge, source, receipt_id
  )
  values (
    v_uid, p_group_id, p_title, p_amount_kurus, p_category_id, p_spent_at,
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
                                  text, text, public.expense_source, uuid)
from public, anon, authenticated;
grant execute on function
  public.add_group_expense_shares(uuid, text, bigint, uuid, jsonb, timestamptz,
                                  text, text, public.expense_source, uuid)
to authenticated;

-- ---------------------------------------------------------------------------
-- 3. save_receipt(): "Kişi…" items
-- ---------------------------------------------------------------------------
-- Same signature as 0011 (create or replace keeps the grants). An item may
-- now carry "shared_with": [user ids] (only with "is_shared": true). Without
-- any such item everything below works exactly as in 0011.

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
    (id, user_id, merchant_name, purchased_at, total_kurus, discount_kurus, image_path, ai_model)
  values
    (p_id, v_uid, btrim(p_merchant), v_spent_at,
     coalesce(nullif(p_total_kurus, 0), v_paid), v_discount, p_image_path, p_ai_model);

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

    if jsonb_typeof(v_item -> 'shared_with') = 'array' then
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
      v_sides := jsonb_set(v_sides, array[v_uid::text],
        to_jsonb(coalesce((v_sides ->> v_uid::text)::bigint, 0) + v_amount % v_n));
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
    v_shares := jsonb_set(v_shares, array[v_uid::text],
      to_jsonb(coalesce((v_shares ->> v_uid::text)::bigint, 0)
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
      p_receipt_id => p_id
    );
  end if;

  return coalesce(v_expense_id, v_group_expense);
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. monthly_category_totals: per-item shares
-- ---------------------------------------------------------------------------
-- Same as 0013, plus: a group expense whose receipt has shared_with items
-- ("custom") counts, per item I'm on, my part of the item (rule b: a / n,
-- plus a mod n when I paid), with the expense taken as my share (so the
-- discount is my side − my share, off the largest category as in 0013).
-- Items I'm not on count nothing; a custom expense with a 0 share is left
-- out. Same columns, so "create or replace" keeps the grants.

create or replace view public.monthly_category_totals
with (security_invoker = true)
as
with portions as (
  select e.id as expense_id, e.receipt_id, false as is_shared, false as custom,
         e.user_id as payer_id, e.category_id, e.spent_at,
         e.amount_kurus as full_amount, e.amount_kurus as amount
  from public.expenses e
  where e.group_id is null and e.user_id = auth.uid()
  union all
  select e.id, e.receipt_id, true, cu.custom,
         e.user_id, e.category_id, e.spent_at,
         case when cu.custom then s.share_kurus else e.amount_kurus end,
         s.share_kurus
  from public.expenses e
  join public.expense_shares s on s.expense_id = e.id
  cross join lateral (
    select exists (
      select 1 from public.receipt_items i
      where i.receipt_id = e.receipt_id and i.shared_with is not null
    ) as custom
  ) cu
  where e.group_id is not null and s.user_id = auth.uid()
    and (not cu.custom or s.share_kurus > 0)
),
item_categories as (
  -- Item totals per category, for the matching side of the receipt (custom:
  -- my part of each item).
  select p.expense_id, i.category_id, c.key,
         sum(case
               when not p.custom then i.total_kurus
               when auth.uid() = any(i.shared_with) then
                 i.total_kurus / cardinality(i.shared_with)
                 + case when p.payer_id = auth.uid()
                        then i.total_kurus % cardinality(i.shared_with)
                        else 0 end
               else 0
             end) as category_total
  from portions p
  join public.receipt_items i
    on i.receipt_id = p.receipt_id and i.is_shared = p.is_shared
  join public.categories c on c.id = i.category_id
  group by p.expense_id, p.custom, i.category_id, c.key
  having not p.custom
      or sum(case when auth.uid() = any(i.shared_with) then i.total_kurus else 0 end) > 0
),
ranked as (
  select ic.expense_id, ic.category_id, ic.category_total,
         sum(ic.category_total) over (partition by ic.expense_id) as side_total,
         row_number() over w as category_rank,
         coalesce(sum(ic.category_total)
                    over (w rows between unbounded preceding and 1 preceding), 0)
           as before_total
  from item_categories ic
  window w as (partition by ic.expense_id
               order by ic.category_total desc, ic.key collate "C")
),
discounted as (
  select r.expense_id, r.category_id, r.category_rank, p.amount, p.full_amount,
         r.category_total
           - least(r.category_total,
                   greatest(0, (r.side_total - p.full_amount) - r.before_total))
           + case when r.category_rank = 1
                  then greatest(0, p.full_amount - r.side_total) else 0 end
           as category_amount
  from ranked r
  join portions p on p.expense_id = r.expense_id
  where r.side_total > 0 and p.full_amount > 0
),
split as (
  select d.expense_id, d.category_id, d.category_rank, d.amount,
         floor(d.amount * d.category_amount / d.full_amount)::bigint as base
  from discounted d
),
split_exact as (
  select sp.expense_id, sp.category_id,
         sp.base + case when sp.category_rank = 1
                        then sp.amount - sum(sp.base) over (partition by sp.expense_id)
                        else 0 end as amount
  from split sp
),
lines as (
  select se.category_id, se.amount, p.spent_at
  from split_exact se
  join portions p on p.expense_id = se.expense_id
  union all
  select p.category_id, p.amount, p.spent_at
  from portions p
  where not exists (select 1 from split sp where sp.expense_id = p.expense_id)
)
select
  auth.uid() as user_id,
  date_trunc('month', l.spent_at at time zone 'Europe/Istanbul')::date as month,
  l.category_id,
  sum(l.amount)::bigint as total_kurus
from lines l
group by 1, 2, 3;

commit;
