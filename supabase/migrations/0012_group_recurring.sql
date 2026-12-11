-- 0012_group_recurring.sql
-- Shared recurring expenses (group rent, task 29).
--   1. recurring_expenses.payer_id: who pays a group item every month
--      (null for personal items: the creator pays them).
--   2. Policies: only the group OWNER creates, edits or stops a group item
--      (0004 let the creator do it). The payer must be a current member,
--      except when the item is being stopped.
--   3. guard_recurring_update: user_id and group_id never change.
--   4. record_group_recurring(): records this month's expense of every due
--      group item of the caller's groups, paid by the item's payer and split
--      equally between the current members. Any member may call it (the
--      first one to open the app records it); the unique
--      (recurring_id, recurring_month) constraint and a lock on the group
--      make a second recording impossible. An item whose payer left the
--      group is skipped until the owner chooses a new payer.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. payer_id
-- ---------------------------------------------------------------------------
-- "on delete set null": a deleted account leaves the item without a payer
-- (it is then skipped) instead of deleting the group's rent.

alter table public.recurring_expenses
  add column payer_id uuid references public.profiles (id) on delete set null,
  add constraint recurring_payer_only_in_groups check (payer_id is null or group_id is not null);

create index recurring_expenses_payer_id_idx on public.recurring_expenses (payer_id);

-- ---------------------------------------------------------------------------
-- 2. Policies (select stays as in 0004: own personal items, and the items
--    of the groups you are a current member of)
-- ---------------------------------------------------------------------------
-- Reading group_members directly is fine: its own policy reads no other
-- table (same as the 0011 settlements policy).

drop policy "recurring: create" on public.recurring_expenses;
drop policy "recurring: creator updates" on public.recurring_expenses;
drop policy "recurring: creator deletes" on public.recurring_expenses;

create policy "recurring: create" on public.recurring_expenses
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (select 1 from public.categories c where c.id = category_id)
    and (
      (group_id is null and payer_id is null)
      or (
        group_id is not null
        and public.is_group_owner(group_id)
        and exists (select 1 from public.group_members m
                    where m.group_id = recurring_expenses.group_id
                      and m.user_id = recurring_expenses.payer_id
                      and m.left_at is null)
      )
    )
  );

create policy "recurring: creator or group owner updates" on public.recurring_expenses
  for update to authenticated
  using (
    (group_id is null and user_id = (select auth.uid()))
    or (group_id is not null and public.is_group_owner(group_id))
  )
  with check (
    exists (select 1 from public.categories c where c.id = category_id)
    and (
      (group_id is null and user_id = (select auth.uid()) and payer_id is null)
      or (
        group_id is not null
        and public.is_group_owner(group_id)
        -- Stopping is allowed even after the payer left.
        and (
          not is_active
          or exists (select 1 from public.group_members m
                     where m.group_id = recurring_expenses.group_id
                       and m.user_id = recurring_expenses.payer_id
                       and m.left_at is null)
        )
      )
    )
  );

create policy "recurring: creator or group owner deletes" on public.recurring_expenses
  for delete to authenticated
  using (
    (group_id is null and user_id = (select auth.uid()))
    or (group_id is not null and public.is_group_owner(group_id))
  );

-- ---------------------------------------------------------------------------
-- 3. guard_recurring_update: creator and group never change
-- ---------------------------------------------------------------------------

create function public.guard_recurring_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if new.user_id <> old.user_id or new.group_id is distinct from old.group_id then
    raise exception 'recurring_owner_cannot_change';
  end if;
  return new;
end;
$$;

create trigger guard_recurring_update before update on public.recurring_expenses
  for each row execute function public.guard_recurring_update();

-- ---------------------------------------------------------------------------
-- 4. record_group_recurring()
-- ---------------------------------------------------------------------------
-- Security definer: the expense row belongs to the PAYER (user_id = payer),
-- which the expenses insert policy only allows for yourself. Everything is
-- checked here instead: only the caller's current groups, only active items
-- whose payer is a current member, only this month (Turkey time, so a wrong
-- phone clock can't record early).

create function public.record_group_recurring()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid        uuid := auth.uid();
  v_today      date := (now() at time zone 'Europe/Istanbul')::date;
  v_month      date := date_trunc('month', v_today)::date;
  v_last_day   int  := extract(day from (date_trunc('month', v_today) + interval '1 month - 1 day'))::int;
  v_item       public.recurring_expenses%rowtype;
  v_due        date;
  v_expense_id uuid;
  v_count      bigint;
  v_base       bigint;
  v_rest       bigint;
  v_recorded   int := 0;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  for v_item in
    select re.*
    from public.recurring_expenses re
    join public.groups g on g.id = re.group_id and g.closed_at is null
    join public.group_members me
      on me.group_id = re.group_id and me.user_id = v_uid and me.left_at is null
    where re.is_active
      and re.payer_id is not null
      -- Short months use their last day (same rule as dueDateInMonth).
      and least(re.day_of_month, v_last_day) <= extract(day from v_today)
      and not exists (select 1 from public.expenses e
                      where e.recurring_id = re.id and e.recurring_month = v_month)
    order by re.group_id, re.id
  loop
    -- Lock the group: nobody joins or leaves while we split.
    perform 1 from public.groups g where g.id = v_item.group_id for update;

    -- The payer must still be a current member; otherwise skip the item
    -- until the owner chooses a new payer.
    if not exists (select 1 from public.group_members m
                   where m.group_id = v_item.group_id
                     and m.user_id = v_item.payer_id
                     and m.left_at is null) then
      continue;
    end if;

    v_due := v_month + (least(v_item.day_of_month, v_last_day) - 1);
    v_expense_id := null;

    insert into public.expenses (
      user_id, group_id, title, amount_kurus, category_id, spent_at,
      source, recurring_id, recurring_month
    )
    values (
      v_item.payer_id, v_item.group_id, v_item.title, v_item.amount_kurus,
      v_item.category_id, v_due::timestamp at time zone 'Europe/Istanbul',
      'manual', v_item.id, v_month
    )
    on conflict (recurring_id, recurring_month) do nothing
    returning id into v_expense_id;

    -- Another member recorded it a moment ago.
    if v_expense_id is null then
      continue;
    end if;

    -- Equal split between the current members, leftover kuruş to the payer
    -- (the same rule as add_group_expense).
    select count(*) into v_count
    from public.group_members m
    where m.group_id = v_item.group_id and m.left_at is null;

    v_base := v_item.amount_kurus / v_count;
    v_rest := v_item.amount_kurus - v_base * v_count;

    insert into public.expense_shares (expense_id, user_id, share_kurus)
    select v_expense_id,
           m.user_id,
           v_base + case when m.user_id = v_item.payer_id then v_rest else 0 end
    from public.group_members m
    where m.group_id = v_item.group_id and m.left_at is null;

    v_recorded := v_recorded + 1;
  end loop;

  return v_recorded;
end;
$$;

revoke execute on function
  public.guard_recurring_update(),
  public.record_group_recurring()
from public, anon, authenticated;

grant execute on function public.record_group_recurring() to authenticated;

commit;
