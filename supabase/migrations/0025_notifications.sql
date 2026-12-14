-- 0025_notifications.sql
-- Task 45: the notification center (bell on Ana Sayfa, "Bildirimler").
-- Built from existing data; only the missing times are added.
--   1. profiles.notifications_seen_at: when I last opened Bildirimler
--      (null = everything unread). Set with mark_notifications_seen(), the
--      server's clock, so it is the same on every device.
--   2. approval_at on expenses, expense_shares and ledger_entries: when the
--      approval state last changed (asked, approved, rejected, sent again).
--      The 0024 triggers and functions set it; rows from before stay null
--      and give no events. The app can't change it (guard trigger).
--   3. my_notifications(): the events of the last 30 days in my current
--      groups (pending approvals: as long as they wait). Bills, rent, bank
--      SMS and budget limits are worked out in the app from data it
--      already loads.
--
-- search_path is empty, so every name is written with its schema.

begin;

-- ---------------------------------------------------------------------------
-- 1. profiles.notifications_seen_at
-- ---------------------------------------------------------------------------

alter table public.profiles
  add column notifications_seen_at timestamptz;

-- Security invoker: "profiles: update own" (0004) lets only the owner
-- change their row.
create function public.mark_notifications_seen()
returns timestamptz
language sql
security invoker
set search_path = ''
as $$
  update public.profiles
  set notifications_seen_at = now()
  where id = auth.uid()
  returning notifications_seen_at;
$$;

revoke execute on function public.mark_notifications_seen() from public, anon;
grant execute on function public.mark_notifications_seen() to authenticated;

-- ---------------------------------------------------------------------------
-- 2. approval_at
-- ---------------------------------------------------------------------------

alter table public.expenses       add column approval_at timestamptz;
alter table public.expense_shares add column approval_at timestamptz;
alter table public.ledger_entries add column approval_at timestamptz;

-- The 0024 trigger functions and guard, plus approval_at (marked "0025").
-- The triggers themselves stay.
create or replace function public.expense_approval_on_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.group_id is not null and new.bill_id is null and new.recurring_id is null
     and new.created_by is not null and new.user_id <> new.created_by then
    new.approval := 'pending';
    new.approval_at := now();   -- 0025
  else
    new.approval := 'approved';
    new.approval_at := null;
  end if;
  new.reject_reason := null;
  return new;
end;
$$;


-- A share > 0 waits for its member, except the payer's and the creator's.
create or replace function public.share_approval_on_insert()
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
    new.approval_at := now();   -- 0025
  else
    new.approval := 'approved';
    new.approval_at := null;
  end if;
  new.reject_reason := null;
  return new;
end;
$$;


-- A manual line waits for the other party when it is added, and again
-- after every edit. An update that changes approval itself is an answer
-- (respond_approval) and is kept.
create or replace function public.ledger_approval_on_write()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.approval is not distinct from old.approval then
    new.approval := 'pending';
    new.reject_reason := null;
    new.approval_at := now();   -- 0025
  end if;
  return new;
end;
$$;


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
          or new.reject_reason is distinct from old.reject_reason
          or new.approval_at is distinct from old.approval_at) then
    raise exception 'approval_cannot_change';
  end if;
  return new;
end;
$$;

-- The 0024 functions, plus approval_at = now() on every answer and resend.
create or replace function public.respond_approval(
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
      set approval = v_state, reject_reason = v_reason, approval_at = now()
      where id = p_id;
      v_done := true;
    end if;
    update public.expense_shares
    set approval = v_state, reject_reason = v_reason, approval_at = now()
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
      set approval = v_state, reject_reason = v_reason, approval_at = now()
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
create or replace function public.resubmit_expense(p_id uuid)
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
  set approval = 'pending', reject_reason = null, approval_at = now()
  where id = p_id and approval = 'rejected';
  v_done := found;
  update public.expense_shares
  set approval = 'pending', reject_reason = null, approval_at = now()
  where expense_id = p_id and approval = 'rejected';
  v_done := v_done or found;

  if not v_done then
    raise exception 'nothing_to_resubmit';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- 3. my_notifications()
-- ---------------------------------------------------------------------------
-- kind:
--   approval_pending   mine to answer (as long as it waits); other_id = who
--                      entered it
--   approval_approved  what I entered was approved / rejected by other_id
--   approval_rejected  (reason = the reason)
--   line_paid          other_id marked a line of mine paid (✓): I was the
--                      debtor of an expense line or a manual line
--   member_joined      other_id joined / left one of my groups after I
--   member_left        joined it (label = the group's name)
-- amount_kurus: the part / line amount, null for members.
-- RLS (security invoker) + only my current groups.

create function public.my_notifications()
returns table (
  kind         text,
  event_at     timestamptz,
  group_id     uuid,
  other_id     uuid,
  label        text,
  amount_kurus bigint,
  reason       text,
  expense_id   uuid,
  receipt_id   uuid,
  entry_id     uuid
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_me    uuid := auth.uid();
  v_since timestamptz := now() - interval '30 days';
begin
  if v_me is null then
    raise exception 'not_signed_in';
  end if;

  return query
  with mine as (
    select m.group_id, m.joined_at
    from public.group_members m
    where m.user_id = v_me and m.left_at is null
  )
  -- Waiting for me: my consent as the payer.
  select 'approval_pending'::text, coalesce(e.approval_at, e.created_at), e.group_id,
         e.created_by, e.title, e.amount_kurus, null::text, e.id, e.receipt_id, null::uuid
  from public.expenses e
  join mine on mine.group_id = e.group_id
  where e.user_id = v_me and e.created_by <> v_me and e.approval = 'pending'
  union all
  -- Waiting for me: my share.
  select 'approval_pending', coalesce(s.approval_at, e.created_at), e.group_id,
         coalesce(e.created_by, e.user_id), e.title, s.share_kurus, null, e.id, e.receipt_id, null
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  join mine on mine.group_id = e.group_id
  where s.user_id = v_me and s.approval = 'pending' and e.approval <> 'rejected'
  union all
  -- Waiting for me: a manual line about me.
  select 'approval_pending', coalesce(le.approval_at, le.updated_at), le.group_id,
         le.created_by, coalesce(le.note, ''), le.amount_kurus, null, null, null, le.id
  from public.ledger_entries le
  join mine on mine.group_id = le.group_id
  where (le.creditor_id = v_me or le.debtor_id = v_me) and le.created_by <> v_me
    and le.approval = 'pending'
  union all
  -- Answers to what I entered: the payer.
  select case e.approval when 'approved' then 'approval_approved' else 'approval_rejected' end,
         e.approval_at, e.group_id, e.user_id, e.title, e.amount_kurus, e.reject_reason,
         e.id, e.receipt_id, null
  from public.expenses e
  join mine on mine.group_id = e.group_id
  where e.created_by = v_me and e.user_id <> v_me
    and e.approval in ('approved', 'rejected') and e.approval_at >= v_since
  union all
  -- Answers to what I entered: a member's share.
  select case s.approval when 'approved' then 'approval_approved' else 'approval_rejected' end,
         s.approval_at, e.group_id, s.user_id, e.title, s.share_kurus, s.reject_reason,
         e.id, e.receipt_id, null
  from public.expense_shares s
  join public.expenses e on e.id = s.expense_id
  join mine on mine.group_id = e.group_id
  where e.created_by = v_me and s.user_id <> v_me
    and s.approval in ('approved', 'rejected') and s.approval_at >= v_since
  union all
  -- Answers to what I entered: a manual line.
  select case le.approval when 'approved' then 'approval_approved' else 'approval_rejected' end,
         le.approval_at, le.group_id,
         case when le.creditor_id = v_me then le.debtor_id else le.creditor_id end,
         coalesce(le.note, ''), le.amount_kurus, le.reject_reason, null, null, le.id
  from public.ledger_entries le
  join mine on mine.group_id = le.group_id
  where le.created_by = v_me
    and le.approval in ('approved', 'rejected') and le.approval_at >= v_since
  union all
  -- ✓ by the person I owed (set_line_paid, 0022).
  select 'line_paid', st.created_at, st.group_id, st.created_by,
         coalesce(e.title, le.note, ''), st.amount_kurus, null,
         st.expense_id, e.receipt_id, st.ledger_entry_id
  from public.settlements st
  join mine on mine.group_id = st.group_id
  left join public.expenses e on e.id = st.expense_id
  left join public.ledger_entries le on le.id = st.ledger_entry_id
  where st.from_user_id = v_me and st.created_by <> v_me
    and (st.expense_id is not null or st.ledger_entry_id is not null)
    and st.created_at >= v_since
  union all
  -- Members who joined after me.
  select 'member_joined', m.joined_at, m.group_id, m.user_id, g.name, null, null, null, null, null
  from public.group_members m
  join mine on mine.group_id = m.group_id
  join public.groups g on g.id = m.group_id
  where m.user_id <> v_me and m.joined_at > mine.joined_at and m.joined_at >= v_since
  union all
  -- Members who left while I was in.
  select 'member_left', m.left_at, m.group_id, m.user_id, g.name, null, null, null, null, null
  from public.group_members m
  join mine on mine.group_id = m.group_id
  join public.groups g on g.id = m.group_id
  where m.user_id <> v_me and m.left_at > mine.joined_at and m.left_at >= v_since;
end;
$$;

revoke execute on function public.my_notifications() from public, anon;
grant execute on function public.my_notifications() to authenticated;

commit;
