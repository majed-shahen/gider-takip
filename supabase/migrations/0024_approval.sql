-- 0024_approval.sql
-- Task 44b: an entry someone else creates about me counts only after I
-- approve it.
--   1. approval ('approved' | 'pending' | 'rejected') + reject_reason on
--      expense_shares (the debtor's part), expenses (the payer's consent
--      when someone else entered it, 0023) and ledger_entries (the other
--      party). Existing rows: 'approved'.
--   2. What starts as pending (triggers, so every path follows the rule):
--        * a group expense entered by someone other than its payer;
--        * a share > 0 of a group expense, for everyone but the payer and
--          the creator;
--        * a manual ledger line, new or edited (the other party).
--      Not for paid group bills (bill_id) or shared recurring items
--      (recurring_id): their creator is the payer and they follow rules
--      everyone agreed on.
--   3. Only approved parts count: a part counts when the expense AND the
--      share are approved. group_balances ("paid" = the counted shares of
--      what I paid, so a group still sums to 0), my_pair_balances,
--      monthly_category_totals (Bütçe, Rapor, AI report); leave and reset
--      read group_balances.
--   4. group_ledger also returns each line's approval and reject_reason
--      (pending and rejected lines are listed, both people see them);
--      set_line_paid refuses a line that isn't approved.
--   5. my_approvals(): what waits for me (incoming) and what I entered that
--      waits for, or was rejected by, someone else (outgoing).
--      respond_approval(kind, id, approve, reason): only my own part.
--      resubmit_expense(id): the creator sends a rejected expense again (a
--      ledger line goes back to pending by being edited).
--   6. leave_group / reset_everything: refused while I have something
--      pending in the group, to answer or entered by me
--      ('pending_approvals_before_leaving'). Rejected entries don't block.
--   7. The client can't change approval columns itself (guard trigger);
--      only the functions above (security definer) do.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. Columns
-- ---------------------------------------------------------------------------

alter table public.expenses
  add column approval text not null default 'approved'
    constraint expenses_approval_check
    check (approval in ('approved', 'pending', 'rejected')),
  add column reject_reason text
    constraint expenses_reject_reason_check
    check (reject_reason is null or char_length(reject_reason) between 1 and 200);

alter table public.expense_shares
  add column approval text not null default 'approved'
    constraint expense_shares_approval_check
    check (approval in ('approved', 'pending', 'rejected')),
  add column reject_reason text
    constraint expense_shares_reject_reason_check
    check (reject_reason is null or char_length(reject_reason) between 1 and 200);

alter table public.ledger_entries
  add column approval text not null default 'approved'
    constraint ledger_entries_approval_check
    check (approval in ('approved', 'pending', 'rejected')),
  add column reject_reason text
    constraint ledger_entries_reject_reason_check
    check (reject_reason is null or char_length(reject_reason) between 1 and 200);

-- ---------------------------------------------------------------------------
-- 2. What starts as pending
-- ---------------------------------------------------------------------------

-- A group expense entered by someone other than its payer waits for the
-- payer. Security definer: the share trigger below reads the expense
-- whoever inserts.
create function public.expense_approval_on_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.group_id is not null and new.bill_id is null and new.recurring_id is null
     and new.created_by is not null and new.user_id <> new.created_by then
    new.approval := 'pending';
  else
    new.approval := 'approved';
  end if;
  new.reject_reason := null;
  return new;
end;
$$;

create trigger expense_approval_on_insert before insert on public.expenses
  for each row execute function public.expense_approval_on_insert();

-- A share > 0 waits for its member, except the payer's and the creator's.
create function public.share_approval_on_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_e public.expenses%rowtype;
begin
  select * into v_e from public.expenses e where e.id = new.expense_id;
  if v_e.group_id is not null and v_e.bill_id is null and v_e.recurring_id is null
     and new.share_kurus > 0
     and new.user_id <> v_e.user_id
     and new.user_id is distinct from v_e.created_by then
    new.approval := 'pending';
  else
    new.approval := 'approved';
  end if;
  new.reject_reason := null;
  return new;
end;
$$;

create trigger share_approval_on_insert before insert on public.expense_shares
  for each row execute function public.share_approval_on_insert();

-- A manual line waits for the other party when it is added, and again
-- after every edit. An update that changes approval itself is an answer
-- (respond_approval) and is kept.
create function public.ledger_approval_on_write()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.approval is not distinct from old.approval then
    new.approval := 'pending';
    new.reject_reason := null;
  end if;
  return new;
end;
$$;

create trigger ledger_approval_on_write before insert or update on public.ledger_entries
  for each row execute function public.ledger_approval_on_write();

-- As 0023, plus: the app (role "authenticated") can't change approval
-- columns; respond_approval / resubmit_expense run as the owner.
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
  if current_user = 'authenticated'
     and (new.approval is distinct from old.approval
          or new.reject_reason is distinct from old.reject_reason) then
    raise exception 'approval_cannot_change';
  end if;
  return new;
end;
$$;

-- Something in [p_group_id] waits for approval that [p_user] must answer,
-- or that [p_user] entered. Rejected entries don't count, nor shares of an
-- expense its payer rejected. Internal (leave_group, reset_everything).
create function public.has_pending_approvals(p_group_id uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
           select 1 from public.expenses e
           where e.group_id = p_group_id and e.approval = 'pending'
             and (e.user_id = p_user or e.created_by = p_user))
      or exists (
           select 1 from public.expense_shares s
           join public.expenses e on e.id = s.expense_id
           where e.group_id = p_group_id and s.approval = 'pending'
             and e.approval <> 'rejected'
             and (s.user_id = p_user or e.created_by = p_user))
      or exists (
           select 1 from public.ledger_entries le
           where le.group_id = p_group_id and le.approval = 'pending'
             and (le.creditor_id = p_user or le.debtor_id = p_user));
$$;

revoke execute on function public.has_pending_approvals(uuid, uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Only approved parts count
-- ---------------------------------------------------------------------------

-- Same columns as 0022. paid = the counted shares of the expenses I paid
-- (equal to the amount once every part is approved), so a group still sums
-- to 0.
create or replace view public.group_balances
with (security_invoker = true)
as
with active as (
  select e.group_id, e.user_id as payer_id, s.user_id, s.share_kurus
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  where e.group_id is not null
    and e.approval = 'approved' and s.approval = 'approved'
),
paid as (
  select a.group_id, a.payer_id as user_id, sum(a.share_kurus) as amount
  from active a
  group by a.group_id, a.payer_id
),
owed as (
  select a.group_id, a.user_id, sum(a.share_kurus) as amount
  from active a
  group by a.group_id, a.user_id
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
),
lent as (
  select le.group_id, le.creditor_id as user_id, sum(le.amount_kurus) as amount
  from public.ledger_entries le
  where le.approval = 'approved'
  group by le.group_id, le.creditor_id
),
borrowed as (
  select le.group_id, le.debtor_id as user_id, sum(le.amount_kurus) as amount
  from public.ledger_entries le
  where le.approval = 'approved'
  group by le.group_id, le.debtor_id
)
select
  m.group_id,
  m.user_id,
  coalesce(p.amount, 0)::bigint as paid_kurus,
  coalesce(o.amount, 0)::bigint as owed_kurus,
  (coalesce(p.amount, 0) - coalesce(o.amount, 0)
   + coalesce(s.amount, 0) - coalesce(r.amount, 0)
   + coalesce(l.amount, 0) - coalesce(b.amount, 0))::bigint as net_kurus
from public.group_members m
left join paid     p on p.group_id = m.group_id and p.user_id = m.user_id
left join owed     o on o.group_id = m.group_id and o.user_id = m.user_id
left join sent     s on s.group_id = m.group_id and s.user_id = m.user_id
left join received r on r.group_id = m.group_id and r.user_id = m.user_id
left join lent     l on l.group_id = m.group_id and l.user_id = m.user_id
left join borrowed b on b.group_id = m.group_id and b.user_id = m.user_id;

-- As 0022, approved parts only (marked "0024" where it differs: the
-- approval filters).
create or replace function public.my_pair_balances(p_group_id uuid)
returns table (user_id uuid, balance_kurus bigint)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  if not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;

  return query
  with parts (other, amount) as (
    select s.user_id, s.share_kurus
    from public.expenses e
    join public.expense_shares s on s.expense_id = e.id
    where e.group_id = p_group_id and e.user_id = v_me and s.user_id <> v_me
      and e.approval = 'approved' and s.approval = 'approved'
    union all
    select e.user_id, -s.share_kurus
    from public.expenses e
    join public.expense_shares s on s.expense_id = e.id
    where e.group_id = p_group_id and s.user_id = v_me and e.user_id <> v_me
      and e.approval = 'approved' and s.approval = 'approved'
    union all
    select le.debtor_id, le.amount_kurus
    from public.ledger_entries le
    where le.group_id = p_group_id and le.creditor_id = v_me
      and le.approval = 'approved'
    union all
    select le.creditor_id, -le.amount_kurus
    from public.ledger_entries le
    where le.group_id = p_group_id and le.debtor_id = v_me
      and le.approval = 'approved'
    union all
    -- A payment to me lowers what they owe; mine to them lowers my debt.
    select st.from_user_id, -st.amount_kurus
    from public.settlements st
    where st.group_id = p_group_id and st.to_user_id = v_me
    union all
    select st.to_user_id, st.amount_kurus
    from public.settlements st
    where st.group_id = p_group_id and st.from_user_id = v_me
  )
  select m.user_id, coalesce(sum(p.amount), 0)::bigint
  from public.group_members m
  left join parts p on p.other = m.user_id
  where m.group_id = p_group_id and m.user_id <> v_me
  group by m.user_id;
end;
$$;

-- As 0020, plus: only approved group parts count (marked "0024").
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
    -- 0024: only approved parts count.
    and e.approval = 'approved' and s.approval = 'approved'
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

-- ---------------------------------------------------------------------------
-- 4. group_ledger + set_line_paid
-- ---------------------------------------------------------------------------
-- As 0022, plus approval and reject_reason per line; created_by is now the
-- real creator of an expense (0023), not its payer. New return type:
-- dropped and re-created.

drop function public.group_ledger(uuid, uuid);

create function public.group_ledger(p_group_id uuid, p_other uuid)
returns table (
  line_key     text,
  kind         text,
  expense_id   uuid,
  part         text,
  receipt_id   uuid,
  entry_id     uuid,
  line_date    timestamptz,
  label        text,
  detail       text,
  amount_kurus bigint,
  creditor_id  uuid,
  debtor_id    uuid,
  paid         boolean,
  created_by   uuid,
  approval     text,
  reject_reason text
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  if not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;
  if p_other is null or p_other = v_me then
    raise exception 'member_not_in_group';
  end if;

  return query
  with ex as (
    select e.id, e.user_id as creditor, s.user_id as debtor, s.share_kurus as share,
           e.title, e.spent_at, e.receipt_id,
           coalesce(e.created_by, e.user_id) as creator,
           -- 0024: the line's state: rejected / pending by either the
           -- payer (whole expense) or the debtor (their part).
           case when 'rejected' in (e.approval, s.approval) then 'rejected'
                when 'pending' in (e.approval, s.approval) then 'pending'
                else 'approved' end as approval,
           coalesce(s.reject_reason, e.reject_reason) as reject_reason
    from public.expenses e
    join public.expense_shares s on s.expense_id = e.id
    where e.group_id = p_group_id
      and s.share_kurus > 0
      and ((e.user_id = v_me and s.user_id = p_other)
           or (e.user_id = p_other and s.user_id = v_me))
  ),
  share_rows as (
    select s.expense_id, array_agg(s.user_id) as ids
    from public.expense_shares s
    where s.expense_id in (select x.id from ex x)
    group by s.expense_id
  ),
  item_parts as (
    select x.id as expense_id,
           case when i.shared_with is null or i.shared_with @> sr.ids
                then 'ortak' else i.id::text end as part,
           i.position,
           case when i.shared_with is null or i.shared_with @> sr.ids
                then null else i.name end as item_name,
           i.total_kurus / coalesce(cardinality(i.shared_with), 1) as w
    from ex x
    join share_rows sr on sr.expense_id = x.id
    join public.receipt_items i on i.receipt_id = x.receipt_id and i.is_shared
    where x.receipt_id is not null
      and (i.shared_with is null or x.debtor = any (i.shared_with))
  ),
  parts as (
    select ip.expense_id, ip.part, min(ip.position) as pos,
           max(ip.item_name) as item_name, sum(ip.w) as w
    from item_parts ip
    group by ip.expense_id, ip.part
  ),
  ranked as (
    select p.*,
           sum(p.w) over (partition by p.expense_id) as w_total,
           row_number() over (partition by p.expense_id
                              order by p.w desc, p.pos) as rnk
    from parts p
  ),
  split as (
    select x.id, x.creditor, x.debtor, x.title, x.spent_at, x.receipt_id,
           r.part, r.item_name, r.pos,
           case when r.w_total > 0 then x.share * r.w / r.w_total
                when r.rnk = 1 then x.share else 0 end as base,
           r.rnk, x.share
    from ex x
    join ranked r on r.expense_id = x.id
  ),
  split_exact as (
    select sp.*,
           sp.base + case when sp.rnk = 1
                          then sp.share - sum(sp.base) over (partition by sp.id)
                          else 0 end as amount
    from split sp
  ),
  expense_lines as (
    -- Receipt parts.
    select se.id, se.part, se.receipt_id, se.spent_at, se.title,
           coalesce(se.item_name, rc.shared_label) as detail,
           se.amount, se.creditor, se.debtor
    from split_exact se
    left join public.receipts rc on rc.id = se.receipt_id
    where se.amount > 0
    union all
    -- Everything else (and a receipt without shared items left).
    select x.id, 'all', x.receipt_id, x.spent_at, x.title, null,
           x.share, x.creditor, x.debtor
    from ex x
    where not exists (select 1 from parts p where p.expense_id = x.id)
  )
  select 'e:' || el.id || ':' || el.part,
         'expense',
         el.id,
         el.part,
         el.receipt_id,
         null::uuid,
         el.spent_at,
         el.title,
         el.detail,
         el.amount::bigint,
         el.creditor,
         el.debtor,
         exists (select 1 from public.settlements st
                 where st.expense_id = el.id and st.line_part = el.part
                   and st.from_user_id = el.debtor),
         xs.creator,
         xs.approval,
         xs.reject_reason
  from expense_lines el
  join ex xs on xs.id = el.id
  union all
  select 'm:' || le.id,
         'manual',
         null::uuid,
         null::text,
         null::uuid,
         le.id,
         (le.entry_date + time '12:00') at time zone 'Europe/Istanbul',
         coalesce(le.note, ''),
         null::text,
         le.amount_kurus,
         le.creditor_id,
         le.debtor_id,
         exists (select 1 from public.settlements st where st.ledger_entry_id = le.id),
         le.created_by,
         le.approval,
         le.reject_reason
  from public.ledger_entries le
  where le.group_id = p_group_id
    and ((le.creditor_id = v_me and le.debtor_id = p_other)
         or (le.creditor_id = p_other and le.debtor_id = v_me))
  union all
  select 'p:' || st.id,
         'payment',
         null::uuid,
         null::text,
         null::uuid,
         null::uuid,
         st.settled_at,
         'Ödeme',
         null::text,
         st.amount_kurus,
         st.from_user_id,
         st.to_user_id,
         false,
         st.created_by,
         'approved'::text,
         null::text
  from public.settlements st
  where st.group_id = p_group_id
    and st.expense_id is null and st.ledger_entry_id is null
    and ((st.from_user_id = v_me and st.to_user_id = p_other)
         or (st.from_user_id = p_other and st.to_user_id = v_me));
end;
$$;

revoke execute on function public.group_ledger(uuid, uuid) from public, anon;
grant execute on function public.group_ledger(uuid, uuid) to authenticated;

-- As 0022, plus: only an approved line can be marked paid.
create or replace function public.set_line_paid(
  p_group_id uuid,
  p_other    uuid,
  p_line_key text,
  p_paid     boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me   uuid := auth.uid();
  v_line record;
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  -- One change at a time per group.
  perform 1 from public.groups g where g.id = p_group_id for update;

  -- group_ledger checks that I'm a current member.
  select * into v_line
  from public.group_ledger(p_group_id, p_other) l
  where l.line_key = p_line_key and l.kind <> 'payment';
  if not found then
    raise exception 'line_not_found';
  end if;
  if v_line.creditor_id <> v_me then
    raise exception 'not_creditor';
  end if;
  -- 0024: a line waiting for approval (or rejected) can't be paid.
  if p_paid and v_line.approval <> 'approved' then
    raise exception 'line_not_approved';
  end if;

  if p_paid then
    if v_line.paid then
      return;
    end if;
    insert into public.settlements
      (group_id, from_user_id, to_user_id, amount_kurus, created_by,
       expense_id, line_part, ledger_entry_id)
    values
      (p_group_id, v_line.debtor_id, v_me, v_line.amount_kurus, v_me,
       v_line.expense_id, v_line.part, v_line.entry_id);
  else
    delete from public.settlements st
    where st.group_id = p_group_id
      and st.from_user_id = v_line.debtor_id
      and ((v_line.expense_id is not null
            and st.expense_id = v_line.expense_id and st.line_part = v_line.part)
           or (v_line.entry_id is not null and st.ledger_entry_id = v_line.entry_id));
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- 5. my_approvals(), respond_approval(), resubmit_expense()
-- ---------------------------------------------------------------------------
-- One row per part:
--   direction 'incoming': mine to answer. other_id = who entered it.
--   direction 'outgoing': I entered it; someone else's part is pending or
--     rejected. other_id = that person.
--   kind 'expense' (id = expense) or 'ledger' (id = ledger entry).
--   i_owe: the part is a debt of mine (a share, or a line where I'm the
--     debtor); false for the payer's consent and for money owed to me.
--   amount_kurus: the share / line amount; the whole amount for the
--     payer's consent.
-- Only groups I'm a current member of (RLS + is_group_member).

create function public.my_approvals()
returns table (
  direction     text,
  kind          text,
  id            uuid,
  group_id      uuid,
  other_id      uuid,
  label         text,
  receipt_id    uuid,
  amount_kurus  bigint,
  i_owe         boolean,
  approval      text,
  reject_reason text,
  line_date     timestamptz
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;

  return query
  -- Incoming: I paid, someone else entered it.
  select 'incoming', 'expense', e.id, e.group_id, e.created_by, e.title, e.receipt_id,
         e.amount_kurus, false, e.approval, e.reject_reason, e.spent_at
  from public.expenses e
  where e.user_id = v_me and e.created_by <> v_me and e.approval = 'pending'
    and public.is_group_member(e.group_id)
  union all
  -- Incoming: my share.
  select 'incoming', 'expense', e.id, e.group_id, coalesce(e.created_by, e.user_id),
         e.title, e.receipt_id, s.share_kurus, true, s.approval, s.reject_reason, e.spent_at
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  where s.user_id = v_me and s.approval = 'pending' and e.approval <> 'rejected'
    and public.is_group_member(e.group_id)
  union all
  -- Incoming: a manual line someone else added about me.
  select 'incoming', 'ledger', le.id, le.group_id, le.created_by, coalesce(le.note, ''), null,
         le.amount_kurus, le.debtor_id = v_me, le.approval, le.reject_reason,
         (le.entry_date + time '12:00') at time zone 'Europe/Istanbul'
  from public.ledger_entries le
  where (le.creditor_id = v_me or le.debtor_id = v_me) and le.created_by <> v_me
    and le.approval = 'pending'
    and public.is_group_member(le.group_id)
  union all
  -- Outgoing: the payer's consent to what I entered.
  select 'outgoing', 'expense', e.id, e.group_id, e.user_id, e.title, e.receipt_id,
         e.amount_kurus, false, e.approval, e.reject_reason, e.spent_at
  from public.expenses e
  where e.created_by = v_me and e.user_id <> v_me and e.approval in ('pending', 'rejected')
    and public.is_group_member(e.group_id)
  union all
  -- Outgoing: other members' shares of what I entered.
  select 'outgoing', 'expense', e.id, e.group_id, s.user_id, e.title, e.receipt_id,
         s.share_kurus, false, s.approval, s.reject_reason, e.spent_at
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  where e.created_by = v_me and s.user_id <> v_me
    and s.approval in ('pending', 'rejected') and e.approval <> 'rejected'
    and public.is_group_member(e.group_id)
  union all
  -- Outgoing: my manual lines.
  select 'outgoing', 'ledger', le.id, le.group_id,
         case when le.creditor_id = v_me then le.debtor_id else le.creditor_id end,
         coalesce(le.note, ''), null, le.amount_kurus, le.debtor_id = v_me,
         le.approval, le.reject_reason,
         (le.entry_date + time '12:00') at time zone 'Europe/Istanbul'
  from public.ledger_entries le
  where le.created_by = v_me and le.approval in ('pending', 'rejected')
    and public.is_group_member(le.group_id);
end;
$$;

-- Onayla / Reddet on my own part: [p_kind] 'expense' (my share, and/or my
-- consent as its payer) or 'ledger'. [p_reason] only with a rejection.
create function public.respond_approval(
  p_kind    text,
  p_id      uuid,
  p_approve boolean,
  p_reason  text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me     uuid := auth.uid();
  v_state  text := case when p_approve then 'approved' else 'rejected' end;
  v_reason text := case when p_approve then null else nullif(btrim(p_reason), '') end;
  v_e      public.expenses%rowtype;
  v_le     public.ledger_entries%rowtype;
  v_done   boolean := false;
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  if p_approve is null then
    raise exception 'bad_request';
  end if;
  if char_length(v_reason) > 200 then
    raise exception 'reason_too_long';
  end if;

  if p_kind = 'expense' then
    select * into v_e from public.expenses e where e.id = p_id for update;
    if not found or v_e.group_id is null or not public.is_group_member(v_e.group_id) then
      raise exception 'entry_not_found';
    end if;
    if v_e.user_id = v_me and v_e.approval = 'pending'
       and v_e.created_by is distinct from v_me then
      update public.expenses
      set approval = v_state, reject_reason = v_reason
      where id = p_id;
      v_done := true;
    end if;
    update public.expense_shares
    set approval = v_state, reject_reason = v_reason
    where expense_id = p_id and user_id = v_me and approval = 'pending';
    v_done := v_done or found;
  elsif p_kind = 'ledger' then
    select * into v_le from public.ledger_entries le where le.id = p_id for update;
    if not found or not public.is_group_member(v_le.group_id) then
      raise exception 'entry_not_found';
    end if;
    if (v_le.creditor_id = v_me or v_le.debtor_id = v_me)
       and v_le.created_by <> v_me and v_le.approval = 'pending' then
      update public.ledger_entries
      set approval = v_state, reject_reason = v_reason
      where id = p_id;
      v_done := true;
    end if;
  else
    raise exception 'bad_request';
  end if;

  if not v_done then
    raise exception 'nothing_to_approve';
  end if;
end;
$$;

-- "Tekrar gönder": the creator sends every rejected part of an expense
-- for approval again.
create function public.resubmit_expense(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me   uuid := auth.uid();
  v_e    public.expenses%rowtype;
  v_done boolean := false;
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  select * into v_e from public.expenses e where e.id = p_id for update;
  if not found or v_e.group_id is null or not public.is_group_member(v_e.group_id) then
    raise exception 'entry_not_found';
  end if;
  if v_e.created_by is distinct from v_me then
    raise exception 'not_entry_creator';
  end if;

  update public.expenses
  set approval = 'pending', reject_reason = null
  where id = p_id and approval = 'rejected';
  v_done := found;
  update public.expense_shares
  set approval = 'pending', reject_reason = null
  where expense_id = p_id and approval = 'rejected';
  v_done := v_done or found;

  if not v_done then
    raise exception 'nothing_to_resubmit';
  end if;
end;
$$;

revoke execute on function
  public.my_approvals(),
  public.respond_approval(text, uuid, boolean, text),
  public.resubmit_expense(uuid)
  from public, anon;
grant execute on function
  public.my_approvals(),
  public.respond_approval(text, uuid, boolean, text),
  public.resubmit_expense(uuid)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Leaving and reset: nothing pending
-- ---------------------------------------------------------------------------

-- As 0011, plus the pending check (marked "0024"). Grants are kept.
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

  -- 0024: nothing may be left waiting for approval (mine to answer, or
  -- mine waiting for someone else).
  if public.has_pending_approvals(p_group_id, v_uid) then
    raise exception 'pending_approvals_before_leaving';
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

-- As 0014, plus the pending check (marked "0024"). Grants are kept.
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

  -- 0024: refused while something waits for approval in one of my groups
  -- (named like the balance check below).
  select g.name into v_group
  from public.group_members m
  join public.groups g on g.id = m.group_id
  where m.user_id = v_uid and m.left_at is null
    and public.has_pending_approvals(m.group_id, v_uid)
  order by g.name, g.id
  limit 1;

  if found then
    raise exception 'pending_approvals_before_leaving' using detail = v_group.name;
  end if;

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

commit;
