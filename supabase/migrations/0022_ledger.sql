-- 0022_ledger.sql
-- Task 42: Ortak Ev "Hesap defteri", a person-to-person ledger.
--
--   1. receipts.shared_label: the "Ortak kısım adı" typed on Tarama Sonucu;
--      save_receipt() gets p_shared_label (new signature: dropped and
--      re-created, the body is 0019's).
--   2. ledger_entries: manual lines between two members ("+ Satır ekle").
--      Written only through save_ledger_entry() / delete_ledger_entry():
--      only the creator, only while unpaid.
--   3. settlements: a payment may be linked to one ledger line (an expense
--      part, or a manual entry). Linked ones are made only by set_line_paid(),
--      by the person who is owed; direct inserts stay unlinked (old flow).
--   4. group_balances: also counts manual entries.
--   5. group_ledger(group, other): every line between me and [other].
--   6. my_pair_balances(group): what each member owes me (+) / I owe (−).
--   7. set_line_paid(group, other, line key, paid).
--
-- No debt simplification: every line is between the payer and one member.

begin;

-- ---------------------------------------------------------------------------
-- 1. receipts.shared_label + save_receipt(p_shared_label)
-- ---------------------------------------------------------------------------

alter table public.receipts
  add column shared_label text,
  add constraint receipts_shared_label_check
    check (shared_label is null
           or (char_length(shared_label) between 1 and 40
               and shared_label = btrim(shared_label)));

-- Same body as 0019; the label is stored on the receipt (members of the
-- group read the receipt through "receipts: read own or group-linked").
drop function public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid);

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
  p_shared_label   text default null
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

revoke execute on function
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid, text)
  from public, anon;
grant execute on function
  public.save_receipt(uuid, text, text, timestamptz, bigint, bigint, text, text, jsonb, uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 2. ledger_entries (manual lines)
-- ---------------------------------------------------------------------------
-- "O bana borçlu" / "Ben ona borçluyum": [debtor_id] owes [creditor_id]
-- [amount_kurus]. Both people see it; the creator may edit or delete it
-- while it isn't paid.

create table public.ledger_entries (
  id           uuid primary key default gen_random_uuid(),
  group_id     uuid not null references public.groups (id) on delete cascade,
  created_by   uuid not null references public.profiles (id) on delete cascade,
  creditor_id  uuid not null references public.profiles (id) on delete cascade,
  debtor_id    uuid not null references public.profiles (id) on delete cascade,
  amount_kurus bigint not null check (amount_kurus > 0),
  note         text check (note is null
                           or (char_length(note) between 1 and 200 and note = btrim(note))),
  entry_date   date not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint ledger_entries_different_users check (creditor_id <> debtor_id),
  constraint ledger_entries_creator_is_party
    check (created_by = creditor_id or created_by = debtor_id)
);

create index ledger_entries_group_id_idx on public.ledger_entries (group_id);

create trigger set_updated_at before update on public.ledger_entries
  for each row execute function public.set_updated_at();

alter table public.ledger_entries enable row level security;

-- Members read; no direct writes (save_ledger_entry / delete_ledger_entry).
create policy "ledger_entries: members read" on public.ledger_entries
  for select to authenticated
  using (public.is_group_member(group_id));

-- ---------------------------------------------------------------------------
-- 3. settlements linked to a line
-- ---------------------------------------------------------------------------
-- expense_id + line_part: a part of a group expense ('all', 'ortak' or a
-- receipt item id). Deleting the expense (delete_expense, undo_bill_paid)
-- removes its paid marks too. ledger_entry_id: a manual line; a paid entry
-- can't be deleted (restrict).

alter table public.settlements
  add column expense_id uuid references public.expenses (id) on delete cascade,
  add column line_part text,
  add column ledger_entry_id uuid references public.ledger_entries (id) on delete restrict,
  add constraint settlements_line_part_check
    check ((expense_id is null) = (line_part is null)),
  add constraint settlements_one_line_check
    check (expense_id is null or ledger_entry_id is null);

create unique index settlements_expense_line_unique
  on public.settlements (expense_id, line_part, from_user_id)
  where expense_id is not null;
create unique index settlements_ledger_entry_unique
  on public.settlements (ledger_entry_id)
  where ledger_entry_id is not null;

-- As 0011, plus: a direct insert can't be linked to a line. Only the
-- person who is owed marks a line paid, through set_line_paid().
drop policy "settlements: payer or receiver creates" on public.settlements;

create policy "settlements: payer or receiver creates" on public.settlements
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and (from_user_id = (select auth.uid()) or to_user_id = (select auth.uid()))
    and expense_id is null and line_part is null and ledger_entry_id is null
    and public.is_group_member(group_id)
    and exists (select 1 from public.group_members m
                where m.group_id = settlements.group_id
                  and m.user_id = from_user_id)
    and exists (select 1 from public.group_members m
                where m.group_id = settlements.group_id
                  and m.user_id = to_user_id)
  );

-- ---------------------------------------------------------------------------
-- 4. group_balances: + manual entries
-- ---------------------------------------------------------------------------
-- Same columns as 0003. A manual entry: the creditor is owed (+), the
-- debtor owes (−); the group still sums to 0.

create or replace view public.group_balances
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
),
lent as (
  select le.group_id, le.creditor_id as user_id, sum(le.amount_kurus) as amount
  from public.ledger_entries le
  group by le.group_id, le.creditor_id
),
borrowed as (
  select le.group_id, le.debtor_id as user_id, sum(le.amount_kurus) as amount
  from public.ledger_entries le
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

-- ---------------------------------------------------------------------------
-- 5. group_ledger(): the lines between me and p_other
-- ---------------------------------------------------------------------------
-- kind 'expense': a group expense one of us paid, where the other has a
--   share > 0. One line per expense ('all'), except receipts:
--     * the Ortak items (no shared_with, or shared with every member the
--       expense has a share row for) → one 'ortak' line,
--     * each "Kişi…" item the debtor is on → its own line (item id).
--   The debtor's stored share is split over these parts in proportion to
--   the debtor's raw part of each (item / its people); the leftover goes
--   to the largest part, so the lines add up exactly to the share (the
--   discount is already in it).
-- kind 'manual': a ledger entry.
-- kind 'payment': an old settlement not linked to a line ("Ödeme"): its
--   payer is the "creditor" of the line, so it lowers what they owe.
-- paid: a settlement linked to the line exists.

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
  created_by   uuid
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
           e.title, e.spent_at, e.receipt_id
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
         el.creditor
  from expense_lines el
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
         le.created_by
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
         st.created_by
  from public.settlements st
  where st.group_id = p_group_id
    and st.expense_id is null and st.ledger_entry_id is null
    and ((st.from_user_id = v_me and st.to_user_id = p_other)
         or (st.from_user_id = p_other and st.to_user_id = v_me));
end;
$$;

-- ---------------------------------------------------------------------------
-- 6. my_pair_balances(): what each other member owes me
-- ---------------------------------------------------------------------------
-- + : they owe me ("sana ₺X"), − : I owe them ("senden ₺X"). The same sums
-- as group_ledger without the item split: the unpaid lines (a paid line's
-- settlement cancels it) plus old payments. Over all members it equals my
-- group_balances net. Every member (current or former) except me.

create function public.my_pair_balances(p_group_id uuid)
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
    union all
    select e.user_id, -s.share_kurus
    from public.expenses e
    join public.expense_shares s on s.expense_id = e.id
    where e.group_id = p_group_id and s.user_id = v_me and e.user_id <> v_me
    union all
    select le.debtor_id, le.amount_kurus
    from public.ledger_entries le
    where le.group_id = p_group_id and le.creditor_id = v_me
    union all
    select le.creditor_id, -le.amount_kurus
    from public.ledger_entries le
    where le.group_id = p_group_id and le.debtor_id = v_me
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

-- ---------------------------------------------------------------------------
-- 7. set_line_paid(): the ✓ on a line, only by the person who is owed
-- ---------------------------------------------------------------------------
-- Paid: a settlement debtor → creditor of the line's amount, linked to the
-- line (so group_balances, leaving and resets see it). Unpaid: removed.

create function public.set_line_paid(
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
-- 8. save_ledger_entry() / delete_ledger_entry()
-- ---------------------------------------------------------------------------

create function public.save_ledger_entry(
  p_id             uuid,
  p_group_id       uuid,
  p_other          uuid,
  p_i_am_creditor  boolean,
  p_amount_kurus   bigint,
  p_note           text,
  p_entry_date     date
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me    uuid := auth.uid();
  v_entry public.ledger_entries%rowtype;
  v_id    uuid;
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  if not public.is_group_member(p_group_id) then
    raise exception 'not_a_member';
  end if;
  if p_other is null or p_other = v_me or not exists (
    select 1 from public.group_members m
    where m.group_id = p_group_id and m.user_id = p_other and m.left_at is null
  ) then
    raise exception 'member_not_in_group';
  end if;
  if p_amount_kurus is null or p_amount_kurus <= 0 then
    raise exception 'invalid_amount';
  end if;
  if p_entry_date is null then
    raise exception 'invalid_date';
  end if;

  if p_id is null then
    insert into public.ledger_entries
      (group_id, created_by, creditor_id, debtor_id, amount_kurus, note, entry_date)
    values
      (p_group_id, v_me,
       case when p_i_am_creditor then v_me else p_other end,
       case when p_i_am_creditor then p_other else v_me end,
       p_amount_kurus, nullif(btrim(p_note), ''), p_entry_date)
    returning id into v_id;
    return v_id;
  end if;

  select * into v_entry from public.ledger_entries le
  where le.id = p_id and le.group_id = p_group_id
  for update;
  if not found then
    raise exception 'entry_not_found';
  end if;
  if v_entry.created_by <> v_me then
    raise exception 'not_entry_creator';
  end if;
  if exists (select 1 from public.settlements st where st.ledger_entry_id = p_id) then
    raise exception 'line_paid';
  end if;

  update public.ledger_entries
  set creditor_id  = case when p_i_am_creditor then v_me else p_other end,
      debtor_id    = case when p_i_am_creditor then p_other else v_me end,
      amount_kurus = p_amount_kurus,
      note         = nullif(btrim(p_note), ''),
      entry_date   = p_entry_date
  where id = p_id;
  return p_id;
end;
$$;

create function public.delete_ledger_entry(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me    uuid := auth.uid();
  v_entry public.ledger_entries%rowtype;
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;
  select * into v_entry from public.ledger_entries le where le.id = p_id for update;
  if not found or not public.is_group_member(v_entry.group_id) then
    raise exception 'entry_not_found';
  end if;
  if v_entry.created_by <> v_me then
    raise exception 'not_entry_creator';
  end if;
  if exists (select 1 from public.settlements st where st.ledger_entry_id = p_id) then
    raise exception 'line_paid';
  end if;
  delete from public.ledger_entries where id = p_id;
end;
$$;

revoke execute on function
  public.group_ledger(uuid, uuid),
  public.my_pair_balances(uuid),
  public.set_line_paid(uuid, uuid, text, boolean),
  public.save_ledger_entry(uuid, uuid, uuid, boolean, bigint, text, date),
  public.delete_ledger_entry(uuid)
  from public, anon;
grant execute on function
  public.group_ledger(uuid, uuid),
  public.my_pair_balances(uuid),
  public.set_line_paid(uuid, uuid, text, boolean),
  public.save_ledger_entry(uuid, uuid, uuid, boolean, bigint, text, date),
  public.delete_ledger_entry(uuid)
  to authenticated;

commit;
