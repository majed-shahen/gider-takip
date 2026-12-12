-- 0013_item_category_budget.sql
-- Item-level budget for receipts (task 30): monthly_category_totals with
-- the new discount rule. Same columns, so "create or replace" keeps the
-- grants from 0003.
--
-- The caller's spending per month and category (Budget and Report):
--   * Personal expenses count in full; group expenses only the caller's
--     share.
--   * A receipt expense counts by its items' categories: the "Ben" items
--     for the personal expense, the "Ortak" items for the group one.
--   * NEW: the expense's discount (its items − its amount) comes off its
--     LARGEST category (ties: the category key); if the discount is bigger
--     than that category, the rest comes off the next one, and so on, never
--     below 0. (0003 spread it over all categories in proportion.)
--   * For a group expense, those category amounts are scaled to the
--     caller's share (rounded down), the leftover kuruş to the largest
--     category, so the parts add up exactly to the share.
--   * Expenses without (usable) receipt items keep their own category.
-- The app computes the same numbers with receiptCategoryParts
-- (mobile/lib/core/models/receipt_category_parts.dart).
-- Months are counted in Turkey time (Europe/Istanbul).

begin;

create or replace view public.monthly_category_totals
with (security_invoker = true)
as
with portions as (
  -- The caller's part of each expense, and the expense's full amount.
  select e.id as expense_id, e.receipt_id, false as is_shared,
         e.category_id, e.spent_at,
         e.amount_kurus as full_amount, e.amount_kurus as amount
  from public.expenses e
  where e.group_id is null and e.user_id = auth.uid()
  union all
  select e.id, e.receipt_id, true,
         e.category_id, e.spent_at,
         e.amount_kurus, s.share_kurus
  from public.expenses e
  join public.expense_shares s on s.expense_id = e.id
  where e.group_id is not null and s.user_id = auth.uid()
),
item_categories as (
  -- Item totals per category, for the matching side of the receipt.
  select p.expense_id, i.category_id, c.key, sum(i.total_kurus) as category_total
  from portions p
  join public.receipt_items i
    on i.receipt_id = p.receipt_id and i.is_shared = p.is_shared
  join public.categories c on c.id = i.category_id
  group by p.expense_id, i.category_id, c.key
),
ranked as (
  -- Largest category first; before_total = the categories ranked above.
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
  -- The discount (side_total − full_amount) taken from the largest
  -- category down. An expense larger than its items (not expected): the
  -- difference goes to the largest category.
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
  -- The caller's part of each category, rounded down. (sum() of bigint is
  -- numeric, so floor() is needed; a plain cast would round.)
  select d.expense_id, d.category_id, d.category_rank, d.amount,
         floor(d.amount * d.category_amount / d.full_amount)::bigint as base
  from discounted d
),
split_exact as (
  -- The rounding leftover to the largest category (rank 1).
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

commit;
