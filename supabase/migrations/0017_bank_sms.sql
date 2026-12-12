-- 0017_bank_sms.sql
-- Bank SMS suggestions on BankAlert (task 34). SMS are read and parsed on the
-- phone only; the raw message never leaves it. bank_transactions (0001) was
-- unused until now, so its columns can change safely:
--   1. card_last4 is dropped: card digits are never stored.
--   2. message_hash -> fingerprint: the parsed fields joined, e.g.
--      "ziraat|online_otp|KENT KART ISLETME|10500|2026-12-08T15:58". Nothing
--      secret is in it, so it needs no hash. The unique (user_id, fingerprint)
--      stays: the same SMS twice never makes two rows.
--   3. kind: 'purchase', or 'online_otp' for an online-payment code SMS (the
--      payment may still fail, so the user decides).
--   4. merchant_raw: not empty, at most 60 characters, no run of 6+ digits,
--      so a card or account number can't be stored even by a bug.
--   5. save_bank_expense(): the expense (personal, or a group expense through
--      add_group_expense) and the transaction's 'added' status in ONE
--      transaction. Safe to retry: an 'added' transaction returns its expense.
--
-- "Aynı harcama, birleştir" (merged) and Yoksay (ignored) are plain updates,
-- which the existing policies allow (0004 / 0007).
-- save_bank_expense is SECURITY INVOKER: RLS applies to every statement.

begin;

-- ---------------------------------------------------------------------------
-- 1–4. bank_transactions columns
-- ---------------------------------------------------------------------------

alter table public.bank_transactions drop column if exists card_last4;

do $$
begin
  if exists (select 1 from information_schema.columns
             where table_schema = 'public' and table_name = 'bank_transactions'
               and column_name = 'message_hash') then
    alter table public.bank_transactions rename column message_hash to fingerprint;
    alter table public.bank_transactions
      rename constraint bank_transactions_message_unique to bank_transactions_fingerprint_unique;
  end if;
end;
$$;

alter table public.bank_transactions
  add column if not exists kind text not null default 'purchase';

alter table public.bank_transactions
  drop constraint if exists bank_transactions_kind_check,
  add constraint bank_transactions_kind_check
    check (kind in ('purchase', 'online_otp')),
  drop constraint if exists bank_transactions_fingerprint_length,
  add constraint bank_transactions_fingerprint_length
    check (btrim(fingerprint) <> '' and char_length(fingerprint) <= 200),
  drop constraint if exists bank_transactions_merchant_clean,
  add constraint bank_transactions_merchant_clean
    check (btrim(merchant_raw) <> '' and char_length(merchant_raw) <= 60
           and merchant_raw !~ '[0-9]{6,}'),
  drop constraint if exists bank_transactions_bank_name_length,
  add constraint bank_transactions_bank_name_length
    check (btrim(bank_name) <> '' and char_length(bank_name) <= 40);

-- ---------------------------------------------------------------------------
-- 5. save_bank_expense()
-- ---------------------------------------------------------------------------

-- Kaydet on BankAlert. p_title is the merchant as the app shows it
-- ("Kent Kart Isletme"); the amount and the time come from the transaction.
create or replace function public.save_bank_expense(
  p_tx_id       uuid,
  p_title       text,
  p_category_id uuid,
  p_group_id    uuid default null
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid     uuid := auth.uid();
  v_tx      public.bank_transactions%rowtype;
  v_expense uuid;
begin
  if v_uid is null then
    raise exception 'not_signed_in';
  end if;

  -- RLS: only my own transactions are visible.
  select * into v_tx from public.bank_transactions
  where id = p_tx_id
  for update;
  if not found then
    raise exception 'bank_tx_not_found';
  end if;

  -- A retried save (lost answer) returns the expense it already made.
  if v_tx.status = 'added' and v_tx.expense_id is not null then
    return v_tx.expense_id;
  end if;

  if p_group_id is null then
    insert into public.expenses (user_id, title, amount_kurus, category_id, spent_at, source)
    values (v_uid, btrim(p_title), v_tx.amount_kurus, p_category_id, v_tx.occurred_at, 'bank')
    returning id into v_expense;
  else
    v_expense := public.add_group_expense(
      p_group_id, btrim(p_title), v_tx.amount_kurus, p_category_id,
      v_tx.occurred_at, null, null, 'bank');
  end if;

  update public.bank_transactions
  set status = 'added', expense_id = v_expense
  where id = p_tx_id;

  return v_expense;
end;
$$;

revoke execute on function public.save_bank_expense(uuid, text, uuid, uuid) from public, anon;
grant execute on function public.save_bank_expense(uuid, text, uuid, uuid) to authenticated;

commit;
