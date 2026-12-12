-- 0015_bill_scanning.sql
-- Scanning utility bills with the receipt camera (task 32).
--   1. bill_type gets 'telefon' (phone bills: Turkcell, Vodafone, ...).
--   2. bills.company, bills.period_month, bills.image_path: what a scanned
--      bill adds (all nullable: manual bills and old rows stay as they are).
--      company and period_month are what the app's duplicate warning
--      compares; image_path keeps the photo as proof (same private bucket
--      and folder as receipts, so no new Storage policy).
--   3. guard_bill_update: only the creator changes company, period or photo
--      (like type, amount and due date).
--   4. reset_personal_data() (0014) also returns the photos of the personal
--      bills it deletes, so the app deletes them from Storage too.
--
-- Privacy (KVKK): a bill's subscriber / installation number, address, name
-- or ID number is never stored. The scan function never asks for them, and
-- the company check below refuses long digit runs as a second line.
--
-- search_path is empty, so every name is written with its schema.

-- 1. Outside the transaction, and nothing below uses 'telefon': a new enum
--    value can't be used in the transaction that adds it ("unsafe use of new
--    value"). "if not exists": safe to run this file again.
alter type public.bill_type add value if not exists 'telefon';

begin;

-- ---------------------------------------------------------------------------
-- 2. New columns
-- ---------------------------------------------------------------------------

alter table public.bills
  add column if not exists company      text,
  add column if not exists period_month date,
  add column if not exists image_path   text;

alter table public.bills drop constraint if exists bills_company_clean;
alter table public.bills drop constraint if exists bills_period_first_day;
alter table public.bills drop constraint if exists bills_image_in_own_folder;

alter table public.bills
  -- A brand name, short, and never a number like an abone/tesisat/TC no.
  add constraint bills_company_clean check (
    company is null
    or (btrim(company) <> '' and char_length(company) <= 60 and company !~ '[0-9]{6,}')
  ),
  -- The billing month, always stored as its 1st day.
  add constraint bills_period_first_day check (
    period_month is null or extract(day from period_month) = 1
  ),
  -- The photo lives in the creator's own folder of the receipts bucket.
  add constraint bills_image_in_own_folder check (
    image_path is null or image_path like user_id::text || '/%'
  );

-- ---------------------------------------------------------------------------
-- 3. guard_bill_update: same as 0003, plus the new columns
-- ---------------------------------------------------------------------------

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
  if new.paid_by is distinct from old.paid_by
     and new.paid_by is not null
     and new.paid_by <> auth.uid() then
    raise exception 'paid_by_must_be_you';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. reset_personal_data(): same as 0014, plus the personal bills' photos
-- ---------------------------------------------------------------------------

create or replace function public.reset_personal_data()
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid         uuid := auth.uid();
  v_photos      text[];
  v_bill_photos text[];
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- Receipts linked to a group expense: keep the Ortak side only.
  -- total = what the group expense records; discount = the Ortak side's part
  -- of the receipt discount (save_receipt split it that way).
  with linked as (
    select r.id, sum(e.amount_kurus) as group_amount
    from public.receipts r
    join public.expenses e on e.receipt_id = r.id and e.group_id is not null
    where r.user_id = v_uid
    group by r.id
  ), shared_items as (
    select i.receipt_id, sum(i.total_kurus) as items_total
    from public.receipt_items i
    join linked l on l.id = i.receipt_id
    where i.is_shared
    group by i.receipt_id
  )
  update public.receipts r
  set total_kurus = l.group_amount,
      discount_kurus = greatest(0, coalesce(s.items_total, 0) - l.group_amount)
  from linked l
  left join shared_items s on s.receipt_id = l.id
  where r.id = l.id and r.user_id = v_uid;

  delete from public.receipt_items i
  using public.receipts r
  where i.receipt_id = r.id
    and r.user_id = v_uid
    and not i.is_shared
    and exists (
      select 1 from public.expenses e
      where e.receipt_id = r.id and e.group_id is not null
    );

  -- Every other receipt goes (items by cascade); remember its photo.
  with gone as (
    delete from public.receipts r
    where r.user_id = v_uid
      and not exists (
        select 1 from public.expenses e
        where e.receipt_id = r.id and e.group_id is not null
      )
    returning r.image_path
  )
  select coalesce(array_agg(image_path) filter (where image_path is not null), '{}')
  into v_photos
  from gone;

  -- Personal rows only: group_id is null.
  delete from public.expenses
  where user_id = v_uid and group_id is null;

  -- Personal bills, and the photos of the scanned ones.
  with gone as (
    delete from public.bills
    where user_id = v_uid and group_id is null
    returning image_path
  )
  select coalesce(array_agg(image_path) filter (where image_path is not null), '{}')
  into v_bill_photos
  from gone;

  delete from public.recurring_expenses
  where user_id = v_uid and group_id is null;

  delete from public.budget_limits where user_id = v_uid;
  delete from public.bank_transactions where user_id = v_uid;
  delete from public.ai_insights where user_id = v_uid;

  update public.profiles
  set monthly_income_kurus = 0
  where id = v_uid;

  return v_photos || v_bill_photos;
end;
$$;

-- (Grants are kept: create or replace doesn't change them.)

commit;
