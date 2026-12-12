-- 0014_data_reset.sql
-- The two reset buttons in Profil (task 31). The account (login, name,
-- settings) always stays, and so does receipt_scans (the daily scan limit).
--   1. reset_personal_data(): deletes the caller's personal data:
--      personal expenses, personal bills, personal recurring items, budget
--      limits, bank transactions, AI insights and receipts; income -> 0.
--      Group data is not touched (group expenses and their shares, group
--      bills and recurring items, settlements, membership).
--      A receipt linked to a group expense is KEPT (the other members open
--      it): only its personal side goes (the Ben items and the personal
--      expense), and its total becomes the group expense's amount.
--      Returns the Storage paths of the deleted receipts' photos: the app
--      deletes them through the Storage API as the user (SQL can't delete
--      the files themselves).
--   2. reset_everything(): the same, then leaves every group with the
--      leave_group rules (0011). Refused while the caller's balance in any
--      group isn't 0 ('settle_before_reset', detail = the group's name).
--
-- Each runs in one transaction: if anything fails, nothing is saved.
-- Security definer (some rows have no delete/update policy for the owner,
-- e.g. receipts' totals), so EVERY statement is limited to auth.uid()'s own
-- rows; there is no user parameter, so nobody can reset someone else.
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. reset_personal_data()
-- ---------------------------------------------------------------------------

create or replace function public.reset_personal_data()
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := auth.uid();
  v_photos text[];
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

  delete from public.bills
  where user_id = v_uid and group_id is null;

  delete from public.recurring_expenses
  where user_id = v_uid and group_id is null;

  delete from public.budget_limits where user_id = v_uid;
  delete from public.bank_transactions where user_id = v_uid;
  delete from public.ai_insights where user_id = v_uid;

  update public.profiles
  set monthly_income_kurus = 0
  where id = v_uid;

  return v_photos;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. reset_everything()
-- ---------------------------------------------------------------------------

create or replace function public.reset_everything()
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := auth.uid();
  v_group  record;
  v_photos text[];
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- Lock my current groups (always in id order) so no expense or
  -- settlement changes a balance between the check and leaving.
  perform 1
  from public.groups g
  where g.id in (
    select m.group_id from public.group_members m
    where m.user_id = v_uid and m.left_at is null
  )
  order by g.id
  for update;

  -- Refused while any balance isn't 0: name the first group (by name).
  select g.name into v_group
  from public.group_members m
  join public.groups g on g.id = m.group_id
  join public.group_balances gb on gb.group_id = m.group_id and gb.user_id = v_uid
  where m.user_id = v_uid and m.left_at is null and gb.net_kurus <> 0
  order by g.name, g.id
  limit 1;

  if found then
    raise exception 'settle_before_reset' using detail = v_group.name;
  end if;

  v_photos := public.reset_personal_data();

  -- The existing leave rules: ownership passes to the oldest member, the
  -- last member closes the group, past expenses stay (left_at is set).
  for v_group in
    select m.group_id from public.group_members m
    where m.user_id = v_uid and m.left_at is null
    order by m.group_id
  loop
    perform public.leave_group(v_group.group_id);
  end loop;

  return v_photos;
end;
$$;

revoke execute on function public.reset_personal_data(), public.reset_everything()
  from public, anon;
grant execute on function public.reset_personal_data(), public.reset_everything()
  to authenticated;

commit;
