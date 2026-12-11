-- 0010_receipt_scanning.sql
-- AI receipt scanning (phase 2):
--   1. receipts.discount_kurus: a discount for the whole receipt, so
--      sum(items) − discount = what was paid can be rebuilt later.
--   2. receipt_scans: one row per scan attempt, written by the
--      scan-receipt Edge Function as the user. It backs the daily limit and
--      gives real numbers for the report (success rate, time, tokens).
--   3. receipt_scans_today(): the caller's scans today (Turkish time).
--   4. save_receipt(): receipt + items + the personal expense in ONE
--      transaction (database.md decision 2).
--
-- Functions are SECURITY INVOKER (like 0009): they run with the caller's
-- rights, so every RLS policy still applies. search_path is empty, so every
-- name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. receipts.discount_kurus
-- ---------------------------------------------------------------------------

alter table public.receipts
  add column discount_kurus bigint not null default 0 check (discount_kurus >= 0);

-- ---------------------------------------------------------------------------
-- 2. receipt_scans
-- ---------------------------------------------------------------------------

create table public.receipt_scans (
  id            bigint generated always as identity primary key,
  user_id       uuid not null default auth.uid()
                references public.profiles (id) on delete cascade,
  created_at    timestamptz not null default now(),
  image_path    text not null,
  model         text not null,
  -- ok / unreadable / not_receipt: what the model answered.
  -- failed: model error, timeout, refusal or an answer that broke the schema.
  status        text not null
                check (status in ('ok', 'unreadable', 'not_receipt', 'failed')),
  duration_ms   integer check (duration_ms >= 0),
  input_tokens  integer check (input_tokens >= 0),
  output_tokens integer check (output_tokens >= 0),
  error         text
);

create index receipt_scans_user_created_idx
  on public.receipt_scans (user_id, created_at desc);

alter table public.receipt_scans enable row level security;

-- Owner reads and inserts. No update or delete policy: a user can't remove
-- rows to reset the daily limit (the rows go with the account).
create policy "receipt_scans: read own" on public.receipt_scans
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "receipt_scans: create own" on public.receipt_scans
  for insert to authenticated
  with check (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- 3. receipt_scans_today()
-- ---------------------------------------------------------------------------

-- The caller's scan attempts since midnight in Turkey. The Edge Function
-- refuses a scan when this reaches its daily limit.
create function public.receipt_scans_today()
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  select count(*)::integer
  from public.receipt_scans s
  where s.user_id = (select auth.uid())
    and s.created_at >= (date_trunc('day', now() at time zone 'Europe/Istanbul')
                         at time zone 'Europe/Istanbul');
$$;

-- ---------------------------------------------------------------------------
-- 4. save_receipt()
-- ---------------------------------------------------------------------------

-- Saves a reviewed receipt and its personal expense; returns the expense id.
--
-- p_id:          the receipt id, made by the app (its photo is already at
--                receipts/{user_id}/{p_id}.jpg).
-- p_total_kurus: "TOPLAM" as printed; 0 or null when it couldn't be read
--                (then what was paid is used).
-- p_items:       [{position, name, normalized_name, quantity, total_kurus,
--                  category_key, is_shared}] (receiptItemRows in the app).
--
-- The expense: title = merchant, amount = sum(items) − discount, category =
-- the most expensive item's (ties: the earlier item), spent_at = purchase
-- time, source 'receipt'. Same rules as splitReceipt in the app.
--
-- "Ortak" items need a group (decision 1), and groups come in phase 3, so
-- they raise 'shared_items_need_group' for now. Phase 3 adds the group
-- expense here via add_group_expense.
--
-- Calling it again with the same p_id (e.g. the answer was lost and the app
-- retries) changes nothing and returns the same expense id.
create function public.save_receipt(
  p_id             uuid,
  p_merchant       text,
  p_badge          text,
  p_purchased_at   timestamptz,
  p_total_kurus    bigint,
  p_discount_kurus bigint,
  p_image_path     text,
  p_ai_model       text,
  p_items          jsonb
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid          uuid := auth.uid();
  v_item         jsonb;
  v_amount       bigint;
  v_category     uuid;
  v_items_total  bigint;
  v_discount     bigint := coalesce(p_discount_kurus, 0);
  v_paid         bigint;
  v_top_amount   bigint := -1;
  v_top_category uuid;
  v_expense_id   uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- Saved before (RLS: only the caller's own receipts are visible).
  if exists (select 1 from public.receipts r where r.id = p_id) then
    select e.id into v_expense_id
    from public.expenses e
    where e.receipt_id = p_id and e.group_id is null;
    return v_expense_id;
  end if;

  if nullif(btrim(p_merchant), '') is null then
    raise exception 'merchant_missing';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'receipt_has_no_items';
  end if;
  if exists (select 1 from jsonb_array_elements(p_items) e
             where coalesce((e ->> 'is_shared')::boolean, false)) then
    raise exception 'shared_items_need_group';
  end if;
  -- The Storage policies already keep uploads in the owner's folder; this
  -- stops a receipt from pointing at someone else's photo.
  if p_image_path is not null and split_part(p_image_path, '/', 1) <> v_uid::text then
    raise exception 'image_not_in_own_folder';
  end if;
  if v_discount < 0 then
    raise exception 'discount_negative';
  end if;

  select coalesce(sum((e ->> 'total_kurus')::bigint), 0) into v_items_total
  from jsonb_array_elements(p_items) e;
  v_paid := v_items_total - least(v_discount, v_items_total);
  if v_paid <= 0 then
    raise exception 'receipt_total_zero';
  end if;

  insert into public.receipts
    (id, user_id, merchant_name, purchased_at, total_kurus, discount_kurus, image_path, ai_model)
  values
    (p_id, v_uid, btrim(p_merchant), coalesce(p_purchased_at, now()),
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
       false);

    -- Strictly greater: on a tie the earlier item keeps it.
    if v_amount > v_top_amount then
      v_top_amount := v_amount;
      v_top_category := v_category;
    end if;
  end loop;

  insert into public.expenses
    (user_id, title, amount_kurus, category_id, spent_at, badge, source, receipt_id)
  values
    (v_uid, btrim(p_merchant), v_paid, v_top_category, coalesce(p_purchased_at, now()),
     nullif(btrim(p_badge), ''), 'receipt', p_id)
  returning id into v_expense_id;

  return v_expense_id;
end;
$$;

-- Only signed-in users (Supabase grants new functions to everyone by default).
revoke execute on function
  public.receipt_scans_today(),
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb)
from public, anon;

grant execute on function
  public.receipt_scans_today(),
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb)
to authenticated;

commit;
