-- 0001_schema.sql
-- Enums, tables, constraints, indexes and the updated_at trigger.
-- Design: docs/database.md. Money is always bigint kuruş (₺183,40 = 18340).
-- Run once on a fresh project. The whole file is one transaction:
-- if anything fails, nothing is created.

begin;

-- ---------------------------------------------------------------------------
-- Enums (fixed lists only; categories are a table)
-- ---------------------------------------------------------------------------

create type public.expense_source as enum ('manual', 'receipt', 'bank');

-- Same value names as the Dart BillType enum.
create type public.bill_type as enum ('elektrik', 'su', 'dogalgaz', 'internet', 'diger');

create type public.group_role as enum ('owner', 'member');

create type public.bank_tx_status as enum ('pending', 'added', 'merged', 'ignored');

-- ---------------------------------------------------------------------------
-- updated_at trigger function (attached to tables at the end of this file)
-- ---------------------------------------------------------------------------

create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- profiles: one row per user, created by the sign-up trigger (0002)
-- ---------------------------------------------------------------------------

create table public.profiles (
  id                     uuid primary key references auth.users (id) on delete cascade,
  display_name           text not null check (btrim(display_name) <> ''),
  monthly_income_kurus   bigint not null default 0 check (monthly_income_kurus >= 0),
  bill_reminders_enabled boolean not null default true,
  bank_reading_enabled   boolean not null default false,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- categories: built-ins (user_id null, seeded in 0006) + custom ones
-- ---------------------------------------------------------------------------

create table public.categories (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid references public.profiles (id) on delete cascade,
  -- Only built-ins have a key; it matches the Dart ExpenseCategory enum name.
  key        text,
  name       text not null check (btrim(name) <> ''),
  icon       text not null,
  -- Theme token name (e.g. 'market'), never a hex value.
  color      text not null,
  created_at timestamptz not null default now(),
  -- A user can't have two categories with the same name. "nulls not distinct"
  -- makes this apply to built-ins (user_id null) too.
  constraint categories_user_name_unique unique nulls not distinct (user_id, name),
  -- Built-ins have a key, custom ones don't.
  constraint categories_key_only_builtin check ((user_id is null) = (key is not null))
);

create unique index categories_key_unique on public.categories (key) where key is not null;
create index categories_user_id_idx on public.categories (user_id);

-- ---------------------------------------------------------------------------
-- groups and members ("Ortak Ev")
-- ---------------------------------------------------------------------------

create table public.groups (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (btrim(name) <> ''),
  -- Default (generate_invite_code) is set in 0003.
  invite_code text not null unique,
  created_by  uuid references public.profiles (id) on delete set null,
  -- Set when the last member leaves. A closed group can't be joined.
  closed_at   timestamptz,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table public.group_members (
  group_id  uuid not null references public.groups (id) on delete cascade,
  user_id   uuid not null references public.profiles (id) on delete cascade,
  role      public.group_role not null default 'member',
  joined_at timestamptz not null default now(),
  -- Set when the member leaves. The row is kept so old balances stay correct.
  -- "Current member" always means left_at is null.
  left_at   timestamptz,
  primary key (group_id, user_id)
);

create index group_members_user_id_idx on public.group_members (user_id);

-- ---------------------------------------------------------------------------
-- receipts and their line items (AI receipt scanning)
-- ---------------------------------------------------------------------------

create table public.receipts (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles (id) on delete cascade,
  merchant_name text not null,
  purchased_at  timestamptz not null,
  total_kurus   bigint not null check (total_kurus > 0),
  -- Path in the private "receipts" Storage bucket: {user_id}/{receipt_id}.jpg
  image_path    text,
  ai_model      text,
  created_at    timestamptz not null default now()
);

create index receipts_user_purchased_idx on public.receipts (user_id, purchased_at desc);

create table public.receipt_items (
  id              uuid primary key default gen_random_uuid(),
  receipt_id      uuid not null references public.receipts (id) on delete cascade,
  position        smallint not null check (position >= 0),
  name            text not null,
  -- Lowercased, cleaned name, for price comparison later.
  normalized_name text,
  -- Not money, so numeric is fine here (e.g. 1.5 kg).
  quantity        numeric(10, 3) check (quantity > 0),
  total_kurus     bigint not null check (total_kurus >= 0),
  category_id     uuid not null references public.categories (id) on delete restrict,
  -- "Ben / Ortak" on ScanResult.
  is_shared       boolean not null default false,
  constraint receipt_items_position_unique unique (receipt_id, position)
);

create index receipt_items_normalized_name_idx on public.receipt_items (normalized_name);
create index receipt_items_category_id_idx on public.receipt_items (category_id);

-- ---------------------------------------------------------------------------
-- bills and recurring expenses
-- ---------------------------------------------------------------------------

create table public.bills (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade,
  group_id     uuid references public.groups (id) on delete cascade,
  type         public.bill_type not null,
  amount_kurus bigint not null check (amount_kurus > 0),
  due_date     date not null,
  paid_at      timestamptz,
  paid_by      uuid references public.profiles (id) on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  -- Whoever paid must come with a paid date. (paid_by may become null later
  -- if that user deletes their account, so the reverse isn't required.)
  constraint bills_paid_by_needs_paid_at check (paid_by is null or paid_at is not null)
);

create index bills_user_due_idx on public.bills (user_id, due_date);
create index bills_group_due_idx on public.bills (group_id, due_date);

create table public.recurring_expenses (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade,
  group_id     uuid references public.groups (id) on delete cascade,
  title        text not null check (btrim(title) <> ''),
  amount_kurus bigint not null check (amount_kurus > 0),
  -- Short months use their last day (same rule as the app).
  day_of_month smallint not null check (day_of_month between 1 and 31),
  category_id  uuid not null references public.categories (id) on delete restrict,
  starts_on    date not null default current_date,
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create index recurring_expenses_user_id_idx on public.recurring_expenses (user_id);
create index recurring_expenses_group_id_idx on public.recurring_expenses (group_id);
create index recurring_expenses_category_id_idx on public.recurring_expenses (category_id);

-- ---------------------------------------------------------------------------
-- expenses: the central table (personal when group_id is null)
-- ---------------------------------------------------------------------------

create table public.expenses (
  id              uuid primary key default gen_random_uuid(),
  -- Who created it and paid it.
  user_id         uuid not null references public.profiles (id) on delete cascade,
  group_id        uuid references public.groups (id) on delete cascade,
  title           text not null check (btrim(title) <> ''),
  amount_kurus    bigint not null check (amount_kurus > 0),
  category_id     uuid not null references public.categories (id) on delete restrict,
  spent_at        timestamptz not null default now(),
  note            text,
  -- Icon-tile text, e.g. 'ŞOK'.
  badge           text,
  source          public.expense_source not null default 'manual',
  receipt_id      uuid references public.receipts (id) on delete set null,
  bill_id         uuid references public.bills (id) on delete cascade,
  recurring_id    uuid references public.recurring_expenses (id) on delete set null,
  -- Which month a recurring expense belongs to (always the 1st of the month).
  recurring_month date check (extract(day from recurring_month) = 1),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  -- A paid bill has exactly one expense (BillsNotifier.markPaid rule).
  constraint expenses_bill_unique unique (bill_id),
  -- Rent can't be added twice for the same month (missingRecurringExpenses rule).
  constraint expenses_recurring_month_unique unique (recurring_id, recurring_month),
  -- A recurring expense always says which month it is for. (recurring_id may
  -- become null later if the recurring item is deleted, so not the reverse.)
  constraint expenses_recurring_needs_month check (recurring_id is null or recurring_month is not null)
);

create index expenses_user_spent_idx on public.expenses (user_id, spent_at desc);
create index expenses_group_spent_idx on public.expenses (group_id, spent_at desc);
create index expenses_receipt_id_idx on public.expenses (receipt_id);
create index expenses_category_id_idx on public.expenses (category_id);

-- ---------------------------------------------------------------------------
-- expense_shares: who owes which part of a group expense.
-- Rows are only created by add_group_expense (0003), so they always add up
-- to the expense amount.
-- ---------------------------------------------------------------------------

create table public.expense_shares (
  expense_id  uuid not null references public.expenses (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  share_kurus bigint not null check (share_kurus >= 0),
  primary key (expense_id, user_id)
);

create index expense_shares_user_id_idx on public.expense_shares (user_id);

-- ---------------------------------------------------------------------------
-- budget_limits: one monthly limit per category (same every month)
-- ---------------------------------------------------------------------------

create table public.budget_limits (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  category_id uuid not null references public.categories (id) on delete restrict,
  limit_kurus bigint not null check (limit_kurus > 0),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  primary key (user_id, category_id)
);

create index budget_limits_category_id_idx on public.budget_limits (category_id);

-- ---------------------------------------------------------------------------
-- settlements: "Hesaplaşma → Ödendi"
-- ---------------------------------------------------------------------------

create table public.settlements (
  id           uuid primary key default gen_random_uuid(),
  group_id     uuid not null references public.groups (id) on delete cascade,
  -- The debtor who paid back.
  from_user_id uuid not null references public.profiles (id) on delete cascade,
  -- Who received the money.
  to_user_id   uuid not null references public.profiles (id) on delete cascade,
  amount_kurus bigint not null check (amount_kurus > 0),
  settled_at   timestamptz not null default now(),
  created_by   uuid references public.profiles (id) on delete set null,
  created_at   timestamptz not null default now(),
  constraint settlements_different_users check (from_user_id <> to_user_id)
);

create index settlements_group_id_idx on public.settlements (group_id);

-- ---------------------------------------------------------------------------
-- bank_transactions: parsed bank SMS / notifications.
-- The raw message text is never stored (privacy / KVKK).
-- ---------------------------------------------------------------------------

create table public.bank_transactions (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade,
  bank_name    text not null,
  card_last4   text check (card_last4 ~ '^[0-9]{4}$'),
  merchant_raw text not null,
  amount_kurus bigint not null check (amount_kurus > 0),
  occurred_at  timestamptz not null,
  -- SHA-256 of the message, computed on the device.
  message_hash text not null,
  status       public.bank_tx_status not null default 'pending',
  -- added: the new bank expense. merged: the existing receipt expense.
  expense_id   uuid references public.expenses (id) on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  -- The same SMS is never processed twice.
  constraint bank_transactions_message_unique unique (user_id, message_hash)
);

create index bank_transactions_user_occurred_idx on public.bank_transactions (user_id, occurred_at desc);
create index bank_transactions_expense_id_idx on public.bank_transactions (expense_id);

-- ---------------------------------------------------------------------------
-- shopping_list_items: optional "Alışveriş listesi"
-- ---------------------------------------------------------------------------

create table public.shopping_list_items (
  id         uuid primary key default gen_random_uuid(),
  group_id   uuid not null references public.groups (id) on delete cascade,
  name       text not null check (btrim(name) <> ''),
  added_by   uuid not null references public.profiles (id) on delete cascade,
  is_done    boolean not null default false,
  done_by    uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index shopping_list_items_group_id_idx on public.shopping_list_items (group_id);

-- ---------------------------------------------------------------------------
-- ai_insights: cached "AI yorumları" for the monthly report.
-- Written only by an edge function (service role).
-- ---------------------------------------------------------------------------

create table public.ai_insights (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles (id) on delete cascade,
  -- Always the 1st of the month.
  month      date not null check (extract(day from month) = 1),
  kind       text not null check (kind in ('trend', 'saving', 'forecast')),
  position   smallint not null check (position >= 0),
  text       text not null,
  created_at timestamptz not null default now(),
  constraint ai_insights_position_unique unique (user_id, month, position)
);

-- ---------------------------------------------------------------------------
-- Attach the updated_at trigger to every table that has updated_at
-- ---------------------------------------------------------------------------

create trigger set_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.groups
  for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.bills
  for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.recurring_expenses
  for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.expenses
  for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.budget_limits
  for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.bank_transactions
  for each row execute function public.set_updated_at();
create trigger set_updated_at before update on public.shopping_list_items
  for each row execute function public.set_updated_at();

commit;
