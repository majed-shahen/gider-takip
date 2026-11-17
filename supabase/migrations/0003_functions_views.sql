-- 0003_functions_views.sql
-- Helper functions for RLS, group actions, guard triggers and two views.
--
-- Security definer functions run with the rights of their owner, so they can
-- skip RLS. Each one therefore:
--   * sets search_path = '' and writes every name with its schema
--     (so nobody can trick it with a look-alike table in another schema),
--   * checks who is calling (auth.uid()) before doing anything.
-- Error messages are short English codes; the app maps them to Turkish.

begin;

-- gen_random_bytes for invite codes. Enabled by default on Supabase.
create extension if not exists pgcrypto with schema extensions;

-- ===========================================================================
-- RLS helpers
-- ===========================================================================

-- True if the caller is a current member of the group.
-- Security definer so that policies on group_members can use it without
-- calling their own policy again (infinite recursion).
create function public.is_group_member(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.group_members m
    where m.group_id = p_group_id
      and m.user_id = auth.uid()
      and m.left_at is null
  );
$$;

-- True if the caller is the current owner of the group.
create function public.is_group_owner(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.group_members m
    where m.group_id = p_group_id
      and m.user_id = auth.uid()
      and m.left_at is null
      and m.role = 'owner'
  );
$$;

-- ===========================================================================
-- Invite codes
-- ===========================================================================

-- 6 characters from 32 easy-to-read ones (no 0/O, no 1/I).
-- Uses cryptographic random bytes so codes can't be guessed.
-- 256 is a multiple of 32, so "byte % 32" picks every character equally.
create function public.generate_invite_code()
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes    bytea;
  v_code     text;
begin
  loop
    v_bytes := extensions.gen_random_bytes(6);
    v_code := '';
    for i in 0..5 loop
      v_code := v_code || substr(v_alphabet, 1 + (get_byte(v_bytes, i) % 32), 1);
    end loop;
    -- Security definer, so this sees every group, not only the caller's.
    exit when not exists (select 1 from public.groups g where g.invite_code = v_code);
  end loop;
  return v_code;
end;
$$;

alter table public.groups
  alter column invite_code set default public.generate_invite_code();

-- ===========================================================================
-- Group actions
-- Clients never write to groups / group_members directly (no RLS policies
-- for that); they call these functions.
-- ===========================================================================

-- Creates a group and makes the caller its owner, in one step.
create function public.create_group(p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_group_id uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;
  if p_name is null or btrim(p_name) = '' then
    raise exception 'group_name_required';
  end if;

  insert into public.groups (name, created_by)
  values (btrim(p_name), v_uid)
  returning id into v_group_id;

  insert into public.group_members (group_id, user_id, role)
  values (v_group_id, v_uid, 'owner');

  return v_group_id;
end;
$$;

-- Joins a group with its invite code ("Kodla katıl"). Security definer
-- because a non-member can't read groups yet. A member who left before is
-- re-activated as a normal member.
create function public.join_group(p_invite_code text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_group_id uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- "for update" locks the group row, so joins/leaves/new expenses of the
  -- same group happen one after another.
  select g.id into v_group_id
  from public.groups g
  where g.invite_code = upper(btrim(p_invite_code))
    and g.closed_at is null
  for update;

  if v_group_id is null then
    raise exception 'invalid_invite_code';
  end if;

  insert into public.group_members as gm (group_id, user_id, role)
  values (v_group_id, v_uid, 'member')
  on conflict (group_id, user_id) do update
    set left_at = null, joined_at = now(), role = 'member'
    where gm.left_at is not null;  -- already a current member: no change

  return v_group_id;
end;
$$;

-- Leaves a group. If the caller is the owner, ownership moves to the
-- longest-standing current member (earliest joined_at). If the caller was
-- the last member, the group is closed.
create function public.leave_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid := auth.uid();
  v_role      public.group_role;
  v_new_owner uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  perform 1 from public.groups g where g.id = p_group_id for update;

  select m.role into v_role
  from public.group_members m
  where m.group_id = p_group_id and m.user_id = v_uid and m.left_at is null;

  if v_role is null then
    raise exception 'not_a_member';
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

-- The owner removes another current member. (To remove yourself, use
-- leave_group.)
create function public.remove_member(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_group_owner(p_group_id) then
    raise exception 'only_owner_can_remove';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'use_leave_group';
  end if;

  perform 1 from public.groups g where g.id = p_group_id for update;

  update public.group_members
  set left_at = now()
  where group_id = p_group_id and user_id = p_user_id and left_at is null;

  if not found then
    raise exception 'not_a_member';
  end if;
end;
$$;

-- Adds a group expense paid by the caller and splits it equally between the
-- current members, in one transaction. Leftover kuruş go to the payer:
-- 10000 / 3 members -> payer 3334, others 3333 each.
-- Used for manual shared expenses, the "Ortak" part of a receipt, paid group
-- bills and group recurring expenses.
create function public.add_group_expense(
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
declare
  v_uid        uuid := auth.uid();
  v_expense_id uuid;
  v_count      bigint;
  v_base       bigint;
  v_rest       bigint;
begin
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
  if p_recurring_id is not null and not exists (
    select 1 from public.recurring_expenses re
    where re.id = p_recurring_id and re.group_id = p_group_id
  ) then
    raise exception 'invalid_recurring';
  end if;

  -- Lock the group so nobody joins or leaves while we split.
  perform 1 from public.groups g where g.id = p_group_id for update;

  insert into public.expenses (
    user_id, group_id, title, amount_kurus, category_id, spent_at, note,
    badge, source, receipt_id, bill_id, recurring_id, recurring_month
  )
  values (
    v_uid, p_group_id, p_title, p_amount_kurus, p_category_id, p_spent_at,
    p_note, p_badge, p_source, p_receipt_id, p_bill_id, p_recurring_id,
    p_recurring_month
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

-- Display names of the current members of the caller's groups (including
-- the caller). profiles itself is owner-only, because a row rule can't hide
-- single columns and monthly_income_kurus must stay private. This function
-- returns only id + display_name, and only for groups the caller is a
-- current member of. Pass a group id, or null for all of the caller's groups.
create function public.group_member_profiles(p_group_id uuid default null)
returns table (group_id uuid, user_id uuid, display_name text, role public.group_role)
language sql
stable
security definer
set search_path = ''
as $$
  select m.group_id, p.id, p.display_name, m.role
  from public.group_members m
  join public.profiles p on p.id = m.user_id
  where m.left_at is null
    and public.is_group_member(m.group_id)
    and (p_group_id is null or m.group_id = p_group_id)
  order by m.group_id, m.joined_at;
$$;

-- ===========================================================================
-- Guard triggers: rules RLS can't express (RLS works on whole rows, not
-- single columns). They are skipped when auth.uid() is null, i.e. for the
-- SQL Editor / service role.
-- ===========================================================================

-- Expenses: owner and group never change (moving a row into a group would
-- skip the share split). The amount of a group expense never changes,
-- because its shares were calculated from it; delete and re-add instead.
create function public.guard_expense_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if new.user_id <> old.user_id or new.group_id is distinct from old.group_id then
    raise exception 'expense_owner_or_group_cannot_change';
  end if;
  if old.group_id is not null and new.amount_kurus <> old.amount_kurus then
    raise exception 'group_expense_amount_cannot_change';
  end if;
  return new;
end;
$$;

create trigger guard_expense_update before update on public.expenses
  for each row execute function public.guard_expense_update();

-- Bills: owner and group never change. In a group, any member may mark a
-- bill paid or unpaid, but only its creator may change type, amount or date.
-- paid_by can only be set to yourself.
create function public.guard_bill_update()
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
     and (new.type, new.amount_kurus, new.due_date)
         is distinct from (old.type, old.amount_kurus, old.due_date) then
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

create trigger guard_bill_update before update on public.bills
  for each row execute function public.guard_bill_update();

-- ===========================================================================
-- Views. security_invoker = true means the view runs with the caller's
-- rights, so the tables' RLS still applies (without it a view would show
-- everyone's data).
-- ===========================================================================

-- One row per (group, member), including members who left (so the group
-- total stays 0). net_kurus > 0: others owe this member ("Sana borçlu").
-- net_kurus < 0: this member owes. The sum over a group is always 0.
create view public.group_balances
with (security_invoker = true)
as
with paid as (
  select e.group_id, e.user_id, sum(e.amount_kurus) as amount
  from public.expenses e
  where e.group_id is not null
  group by e.group_id, e.user_id
),
owed as (
  select e.group_id, s.user_id, sum(s.share_kurus) as amount
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  group by e.group_id, s.user_id
),
sent as (
  select st.group_id, st.from_user_id as user_id, sum(st.amount_kurus) as amount
  from public.settlements st
  group by st.group_id, st.from_user_id
),
received as (
  select st.group_id, st.to_user_id as user_id, sum(st.amount_kurus) as amount
  from public.settlements st
  group by st.group_id, st.to_user_id
)
select
  m.group_id,
  m.user_id,
  coalesce(p.amount, 0)::bigint as paid_kurus,
  coalesce(o.amount, 0)::bigint as owed_kurus,
  (coalesce(p.amount, 0) - coalesce(o.amount, 0)
   + coalesce(s.amount, 0) - coalesce(r.amount, 0))::bigint as net_kurus
from public.group_members m
left join paid     p on p.group_id = m.group_id and p.user_id = m.user_id
left join owed     o on o.group_id = m.group_id and o.user_id = m.user_id
left join sent     s on s.group_id = m.group_id and s.user_id = m.user_id
left join received r on r.group_id = m.group_id and r.user_id = m.user_id;

-- The caller's spending per month and category (Budget and Report).
--   * Personal expenses count in full.
--   * Group expenses count only the caller's share.
--   * Receipt expenses are split across their items' categories, in
--     proportion to item totals ("Ben" items for the personal expense,
--     "Ortak" items for the group one). Leftover kuruş from rounding go to
--     the biggest category, so the totals always match exactly.
-- Months are counted in Turkey time (Europe/Istanbul).
create view public.monthly_category_totals
with (security_invoker = true)
as
with portions as (
  -- The caller's part of each expense.
  select e.id as expense_id, e.receipt_id, false as is_shared,
         e.category_id, e.spent_at, e.amount_kurus as amount
  from public.expenses e
  where e.group_id is null and e.user_id = auth.uid()
  union all
  select e.id, e.receipt_id, true,
         e.category_id, e.spent_at, s.share_kurus
  from public.expenses e
  join public.expense_shares s on s.expense_id = e.id
  where e.group_id is not null and s.user_id = auth.uid()
),
item_categories as (
  -- Item totals per category, for the matching side of the receipt.
  select p.expense_id, i.category_id, sum(i.total_kurus) as category_total
  from portions p
  join public.receipt_items i
    on i.receipt_id = p.receipt_id and i.is_shared = p.is_shared
  group by p.expense_id, i.category_id
),
ranked as (
  select ic.*,
         sum(ic.category_total) over (partition by ic.expense_id) as side_total,
         row_number() over (partition by ic.expense_id
                            order by ic.category_total desc, ic.category_id) as category_rank
  from item_categories ic
),
split as (
  -- Proportional part, rounded down.
  select r.expense_id, r.category_id, r.category_rank,
         floor(p.amount * r.category_total / r.side_total)::bigint as base
  from ranked r
  join portions p on p.expense_id = r.expense_id
  where r.side_total > 0
),
split_exact as (
  -- Give the rounding leftover to the biggest category (rank 1).
  select sp.expense_id, sp.category_id,
         sp.base + case when sp.category_rank = 1
                        then p.amount - sum(sp.base) over (partition by sp.expense_id)
                        else 0 end as amount
  from split sp
  join portions p on p.expense_id = sp.expense_id
),
lines as (
  select se.category_id, se.amount, p.spent_at
  from split_exact se
  join portions p on p.expense_id = se.expense_id
  union all
  -- Expenses without (usable) receipt items keep their own category.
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

-- ===========================================================================
-- Who may call what. Supabase lets everyone (including signed-out "anon")
-- execute new functions by default, so take that away first.
-- ===========================================================================

revoke execute on function
  public.set_updated_at(),
  public.is_group_member(uuid),
  public.is_group_owner(uuid),
  public.generate_invite_code(),
  public.create_group(text),
  public.join_group(text),
  public.leave_group(uuid),
  public.remove_member(uuid, uuid),
  public.add_group_expense(uuid, text, bigint, uuid, timestamptz, text, text,
                           public.expense_source, uuid, uuid, uuid, date),
  public.group_member_profiles(uuid),
  public.guard_expense_update(),
  public.guard_bill_update()
from public, anon, authenticated;

-- Trigger functions and generate_invite_code are not granted: triggers don't
-- need it, and the invite code default only runs inside create_group.
grant execute on function
  public.is_group_member(uuid),
  public.is_group_owner(uuid),
  public.create_group(text),
  public.join_group(text),
  public.leave_group(uuid),
  public.remove_member(uuid, uuid),
  public.add_group_expense(uuid, text, bigint, uuid, timestamptz, text, text,
                           public.expense_source, uuid, uuid, uuid, date),
  public.group_member_profiles(uuid)
to authenticated;

revoke all on public.group_balances, public.monthly_category_totals from anon;
grant select on public.group_balances, public.monthly_category_totals to authenticated;

commit;
