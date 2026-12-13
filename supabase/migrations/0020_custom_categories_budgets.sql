-- 0020_custom_categories_budgets.sql
-- Task 39: custom categories and combined budget limits.
--
--   1. categories: custom names max 24 chars, unique per user ignoring case,
--      never a built-in's name. Writes only through save_category() and
--      delete_category() (the direct insert/update/delete policies go).
--      delete_category() moves everything in the category to "Diğer".
--   2. budget_limits → budgets + budget_categories: one limit (one amount)
--      for one or more categories. A category can be in only ONE limit: the
--      primary key (user_id, category_id) of budget_categories. Existing
--      limits are copied (one budget per old row). Writes only through
--      save_budget(); deleting a budget is a plain delete (RLS: owner).
--   3. reset_personal_data(): deletes budgets instead of budget_limits.
--   4. monthly_category_totals: a category the caller can't read (another
--      group member's custom one) counts as "Diğer".

begin;

-- ---------------------------------------------------------------------------
-- 1. categories
-- ---------------------------------------------------------------------------

alter table public.categories
  add constraint categories_custom_name_length
    check (user_id is null or char_length(name) <= 24),
  add constraint categories_name_trimmed check (name = btrim(name));

-- "Market" and "market" are the same name for one user.
create unique index categories_user_lower_name_unique
  on public.categories (user_id, lower(name))
  where user_id is not null;

drop policy "categories: create own" on public.categories;
drop policy "categories: update own" on public.categories;
drop policy "categories: delete own" on public.categories;

-- Creates (p_id null) or edits one of my custom categories. p_icon is a
-- Material icon name from the app's fixed set, p_color a CategoryColor
-- token (never a hex value). Returns the id.
create or replace function public.save_category(
  p_id    uuid,
  p_name  text,
  p_icon  text,
  p_color text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_name text := btrim(coalesce(p_name, ''));
  v_id   uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;
  if char_length(v_name) not between 1 and 24 then
    raise exception 'invalid_category_name';
  end if;
  if p_icon is null or p_icon !~ '^[a-z0-9_]{1,40}$' then
    raise exception 'invalid_category_icon';
  end if;
  if p_color is null or p_color not in
       ('market', 'yemeIcme', 'ulasim', 'temizlik', 'eglence', 'fatura', 'kira', 'neutral') then
    raise exception 'invalid_category_color';
  end if;

  -- Same name as a built-in, or as another of my categories.
  if exists (
    select 1 from public.categories c
    where lower(c.name) = lower(v_name)
      and (c.user_id is null or (c.user_id = v_uid and c.id is distinct from p_id))
  ) then
    raise exception 'category_name_taken';
  end if;

  if p_id is null then
    insert into public.categories (user_id, name, icon, color)
    values (v_uid, v_name, p_icon, p_color)
    returning id into v_id;
  else
    update public.categories
    set name = v_name, icon = p_icon, color = p_color
    where id = p_id and user_id = v_uid and key is null
    returning id into v_id;
    if v_id is null then
      raise exception 'category_not_found';
    end if;
  end if;
  return v_id;
exception
  -- Two saves at once with the same name: the unique index decides.
  when unique_violation then
    raise exception 'category_name_taken';
end;
$$;

-- Deletes one of my custom categories. Everything in it (expenses, receipt
-- items, recurring expenses) moves to "Diğer", and it leaves its budget
-- limit (a limit left without categories is deleted). Returns how many
-- expenses moved. All in this one transaction.
create or replace function public.delete_category(p_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := auth.uid();
  v_diger uuid;
  v_moved integer;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- Lock it, so nothing new is added to it while it is being emptied.
  perform 1 from public.categories c
  where c.id = p_id and c.user_id = v_uid and c.key is null
  for update;
  if not found then
    raise exception 'category_not_found';
  end if;

  select c.id into strict v_diger from public.categories c where c.key = 'diger';

  -- Only I can have used my category (inserts check that the category is
  -- visible), but group rows are matched too: whoever created them.
  update public.expenses set category_id = v_diger where category_id = p_id;
  get diagnostics v_moved = row_count;
  update public.receipt_items set category_id = v_diger where category_id = p_id;
  update public.recurring_expenses set category_id = v_diger where category_id = p_id;

  with gone as (
    delete from public.budget_categories bc
    where bc.category_id = p_id
    returning bc.budget_id
  )
  delete from public.budgets b
  where b.id in (select budget_id from gone)
    and not exists (
      select 1 from public.budget_categories bc
      where bc.budget_id = b.id and bc.category_id <> p_id
    );

  delete from public.categories where id = p_id;
  return v_moved;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. budgets + budget_categories (replace budget_limits)
-- ---------------------------------------------------------------------------

create table public.budgets (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  -- Null: the app shows the category names, e.g. "Market + Yeme-İçme".
  name        text check (name is null or (name = btrim(name) and char_length(name) between 1 and 40)),
  limit_kurus bigint not null check (limit_kurus > 0),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  -- Target of budget_categories' (budget_id, user_id) foreign key, so a
  -- category row always has its budget's owner.
  constraint budgets_id_user_unique unique (id, user_id)
);

create index budgets_user_id_idx on public.budgets (user_id);

create trigger set_updated_at before update on public.budgets
  for each row execute function public.set_updated_at();

create table public.budget_categories (
  budget_id   uuid not null,
  user_id     uuid not null,
  category_id uuid not null references public.categories (id) on delete cascade,
  -- A category can be in only ONE of my limits.
  primary key (user_id, category_id),
  foreign key (budget_id, user_id)
    references public.budgets (id, user_id) on delete cascade
);

create index budget_categories_budget_id_idx on public.budget_categories (budget_id);
create index budget_categories_category_id_idx on public.budget_categories (category_id);

-- Copy the old one-category limits: one budget each, same order.
do $$
declare
  v_old        bigint;
  v_budgets    bigint;
  v_categories bigint;
begin
  select count(*) into v_old from public.budget_limits;

  with src as materialized (
    select gen_random_uuid() as id, l.user_id, l.category_id, l.limit_kurus,
           l.created_at, l.updated_at
    from public.budget_limits l
  ), new_budgets as (
    insert into public.budgets (id, user_id, limit_kurus, created_at, updated_at)
    select id, user_id, limit_kurus, created_at, updated_at from src
    returning id, user_id
  )
  insert into public.budget_categories (budget_id, user_id, category_id)
  select s.id, s.user_id, s.category_id
  from src s
  join new_budgets nb on nb.id = s.id;

  select count(*) into v_budgets from public.budgets;
  select count(*) into v_categories from public.budget_categories;

  -- Nothing may be lost: otherwise the whole migration rolls back.
  if v_budgets <> v_old or v_categories <> v_old then
    raise exception 'budget copy mismatch: % old, % budgets, % categories',
      v_old, v_budgets, v_categories;
  end if;
end;
$$;

drop table public.budget_limits;

alter table public.budgets           enable row level security;
alter table public.budget_categories enable row level security;

create policy "budgets: read own" on public.budgets
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "budgets: delete own" on public.budgets
  for delete to authenticated
  using (user_id = (select auth.uid()));

create policy "budget_categories: read own" on public.budget_categories
  for select to authenticated
  using (user_id = (select auth.uid()));

-- Creates (p_id null) or edits one of my limits: amount, name (null = the
-- category names) and its categories (the list replaces the old one).
-- Returns the id.
create or replace function public.save_budget(
  p_id           uuid,
  p_name         text,
  p_limit_kurus  bigint,
  p_category_ids uuid[]
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_name text := nullif(btrim(coalesce(p_name, '')), '');
  v_id   uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;
  if p_limit_kurus is null or p_limit_kurus <= 0 then
    raise exception 'invalid_amount';
  end if;
  if coalesce(cardinality(p_category_ids), 0) = 0
     or array_position(p_category_ids, null) is not null then
    raise exception 'invalid_category';
  end if;
  -- Built-ins and my own categories only.
  if exists (
    select 1 from unnest(p_category_ids) as x(id)
    where not exists (
      select 1 from public.categories c
      where c.id = x.id and (c.user_id is null or c.user_id = v_uid)
    )
  ) then
    raise exception 'invalid_category';
  end if;

  if p_id is null then
    insert into public.budgets (user_id, name, limit_kurus)
    values (v_uid, v_name, p_limit_kurus)
    returning id into v_id;
  else
    update public.budgets
    set name = v_name, limit_kurus = p_limit_kurus
    where id = p_id and user_id = v_uid
    returning id into v_id;
    if v_id is null then
      raise exception 'budget_not_found';
    end if;
    delete from public.budget_categories
    where budget_id = v_id and category_id <> all (p_category_ids);
  end if;

  insert into public.budget_categories (budget_id, user_id, category_id)
  select distinct v_id, v_uid, x.id
  from unnest(p_category_ids) as x(id)
  where not exists (
    select 1 from public.budget_categories bc
    where bc.budget_id = v_id and bc.category_id = x.id
  );

  return v_id;
exception
  -- The category is already in another of my limits (primary key).
  when unique_violation then
    raise exception 'category_already_limited';
end;
$$;

revoke execute on function
  public.save_category(uuid, text, text, text),
  public.delete_category(uuid),
  public.save_budget(uuid, text, bigint, uuid[])
from public, anon, authenticated;
grant execute on function
  public.save_category(uuid, text, text, text),
  public.delete_category(uuid),
  public.save_budget(uuid, text, bigint, uuid[])
to authenticated;

-- ---------------------------------------------------------------------------
-- 3. reset_personal_data(): same as 0015, budgets instead of budget_limits.
--    Custom categories are kept (group rows may still use them).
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

  delete from public.budgets where user_id = v_uid;
  delete from public.bank_transactions where user_id = v_uid;
  delete from public.ai_insights where user_id = v_uid;

  update public.profiles
  set monthly_income_kurus = 0
  where id = v_uid;

  return v_photos || v_bill_photos;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. monthly_category_totals: same as 0019, plus: a category I can't read
--    (another member's custom one, hidden by RLS) counts as "Diğer". Ties
--    between equal categories: the built-in key, else the id (the app's
--    ExpenseCategory.key). Same columns, so "create or replace" keeps the
--    grants.
-- ---------------------------------------------------------------------------

create or replace view public.monthly_category_totals
with (security_invoker = true)
as
with diger as (
  select c.id from public.categories c where c.key = 'diger'
),
portions as (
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
  -- Item totals per (visible) category, for the matching side of the
  -- receipt (custom: my part of each item).
  select p.expense_id,
         coalesce(c.id, (select id from diger)) as category_id,
         coalesce(c.key, c.id::text, 'diger') as sort_key,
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
  left join public.categories c on c.id = i.category_id
  group by p.expense_id, p.custom, 2, 3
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
               order by ic.category_total desc, ic.sort_key collate "C")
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
  select coalesce(c.id, (select id from diger)), p.amount, p.spent_at
  from portions p
  left join public.categories c on c.id = p.category_id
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
