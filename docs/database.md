# Database design — Payım (Supabase / PostgreSQL)

Status: the final schema after migrations `0001`–`0028` (all applied; `supabase/tests/rls_check.sql`
195 / 195). 19 tables; `budget_limits` (0001) was replaced by `budgets` + `budget_categories` in 0020.
The SQL files in `supabase/migrations/` are the source of truth; this page explains them.

## 0. Principles

- **Money:** always `bigint` in kuruş (₺183,40 = 18340), with `check (x > 0)` or `check (x >= 0)`.
  Never `numeric` or `float` for money. A quantity (1.5 kg) is not money, so `numeric(10,3)` is allowed there.
- **IDs:** `uuid` with `default gen_random_uuid()`. A user id is always `auth.users.id`.
- **Time:** `timestamptz` for moments (`spent_at`, `paid_at`), `date` for calendar days (`due_date`, `month`).
  A `month` column always stores the 1st day of that month (e.g. `2026-11-01`).
- **Audit columns:** every table has `created_at timestamptz not null default now()`.
  Tables that can be edited also have `updated_at`, set by one shared trigger (`set_updated_at`).
- **Mine vs shared:** `group_id is null` = personal, `group_id is not null` = shared with that group.
  This replaces the Dart `ExpenseOwner` enum.
- **Enums:** a Postgres `enum` only for lists that never change at runtime:
  - `expense_source`: `manual`, `receipt`, `bank`
  - `bill_type`: `elektrik`, `su`, `dogalgaz`, `internet`, `diger`, `telefon` (added in 0015)
  - `group_role`: `owner`, `member`
  - `bank_tx_status`: `pending`, `added`, `merged`, `ignored`

  Categories are a **table**, not an enum, because users can add their own ("+ Yeni").
- **Foreign keys:** `on delete cascade` for child rows that mean nothing without their parent
  (shares, receipt items, members). Otherwise `on delete restrict` or `set null`, as noted per table.

## 1. Tables

### profiles
One row per user, created automatically by a trigger (`handle_new_user`) when someone signs up.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | FK → `auth.users.id` on delete cascade |
| `display_name` | `text not null` | Taken from sign-up metadata |
| `monthly_income_kurus` | `bigint not null default 0` | `check (>= 0)` |
| `bill_reminders_enabled` | `boolean not null default true` | "Son ödeme günü hatırlat" |
| `bank_reading_enabled` | `boolean not null default false` | "Banka mesajlarını oku" |
| `reminder_days_before` | `smallint not null default 3` | 0021: first bill reminder, 1–14 days before the due day |
| `reminder_every_days` | `smallint not null default 3` | 0021: then every N days (1–7, ≤ days before); the due day always gets one |
| `reminder_times` | `smallint[] not null default '{600}'` | 0021: 1–3 different times, minutes after midnight in 5-minute steps (`valid_reminder_times()`) |
| `notifications_seen_at` | `timestamptz null` | 0025: when I last opened Bildirimler (server time, `mark_notifications_seen()`); null = everything unread |
| `language` | `text null` | 0028: `tr` or `en` (`check`); null = never chosen, the app follows the phone's language |
| `created_at`, `updated_at` | `timestamptz` | |

### categories
Built-in categories (`user_id is null`) plus each user's custom ones.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid null` | FK → `profiles` on delete cascade. Null = built-in |
| `key` | `text null` | Only for built-ins; matches the Dart enum name (`market`, `yemeIcme`…) |
| `name` | `text not null` | Turkish label shown in the UI |
| `icon` | `text not null` | Icon name |
| `color` | `text not null` | Theme color token name (e.g. `market`), not a hex value |
| `created_at` | `timestamptz` | |

- Unique: `(user_id, name)`, `(user_id, lower(name))` for custom ones, and `key` unique where
  not null. A custom name is 1–24 characters and never a built-in's name (0020).
- Seeded built-ins: `market`, `yemeIcme`, `ulasim`, `temizlik`, `eglence`, `fatura`, `kira`,
  `kisiselBakim`, plus `sebzeMeyve` and `diger` (needed for receipt items and Report; the
  Dart enum gets them when scanning is built).
- Custom categories are written only through `save_category()` and `delete_category()` (0020).
  `delete_category()` moves its expenses, receipt items and recurring items to "Diğer" and takes
  it out of its budget limit, in one transaction. Another user's custom category can't be read,
  so a group member sees it as "Diğer".

### expenses
The central table. Personal and group expenses.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid not null` | FK → `profiles`. Who **paid** it (before 0023 also always the creator) |
| `created_by` | `uuid null default auth.uid()` | 0023: FK → `profiles` on delete set null. Who entered it ("Kim ödedi?" lets another member pay); old rows were set to `user_id` |
| `group_id` | `uuid null` | FK → `groups` on delete cascade. Null = personal |
| `title` | `text not null` | |
| `amount_kurus` | `bigint not null` | `check (> 0)` |
| `category_id` | `uuid not null` | FK → `categories` on delete restrict |
| `spent_at` | `timestamptz not null` | |
| `note` | `text null` | |
| `badge` | `text null` | Icon-tile text, e.g. "ŞOK" |
| `source` | `expense_source not null default 'manual'` | |
| `receipt_id` | `uuid null` | FK → `receipts` on delete set null |
| `bill_id` | `uuid null` | FK → `bills` on delete set null (0026): the payer's expense outlives the bill |
| `recurring_id` | `uuid null` | FK → `recurring_expenses` on delete set null |
| `recurring_month` | `date null` | Which month a recurring expense belongs to |
| `approval` | `text not null default 'approved'` | 0024: `approved` / `pending` / `rejected`. Pending when someone other than the payer entered a group expense |
| `reject_reason` | `text null` | 0024: 1–200 characters |
| `approval_at` | `timestamptz null` | 0025: when the approval state last changed |
| `created_at`, `updated_at` | `timestamptz` | |

- Unique: `bill_id` (where not null): a paid bill has exactly one expense, the same rule as `BillsNotifier.markPaid` today.
- Unique: `(recurring_id, recurring_month)` (where not null): rent can never be added twice for a month, the same rule as `missingRecurringExpenses` today.
- Check: a `recurring_id` needs a `recurring_month` (not the reverse, because `recurring_id` is set
  to null when its recurring item is deleted).
- Indexes: `(user_id, spent_at desc)` for Home/History, `(group_id, spent_at desc)` for GroupDetail,
  `(receipt_id)`.
- For an expense created from a receipt, `category_id` is the category of its most expensive
  item (used for the icon only). Category totals use the items (see `monthly_category_totals`).

### expense_shares
Only for group expenses: how much of the expense each member owes.

| Column | Type | Notes |
|---|---|---|
| `expense_id` | `uuid` | FK → `expenses` on delete cascade |
| `user_id` | `uuid` | FK → `profiles` |
| `share_kurus` | `bigint not null` | `check (>= 0)` |
| `approval`, `reject_reason`, `approval_at` | as on `expenses` | 0024 / 0025: the debtor's consent to their share |

- PK: `(expense_id, user_id)`. Index: `(user_id)`.
- The shares of an expense always add up to `amount_kurus`. This is guaranteed because group
  expenses are only created through functions (`create_group_expense`, `add_group_expense_shares`,
  `record_group_recurring`; section 1, Functions).

### receipts
A scanned receipt (header data). The line items are in `receipt_items`.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid not null` | FK → `profiles` on delete cascade |
| `merchant_name` | `text not null` | e.g. "ŞOK Market" |
| `purchased_at` | `timestamptz not null` | Date/time printed on the receipt |
| `total_kurus` | `bigint not null` | `check (> 0)`. "TOPLAM" as printed |
| `discount_kurus` | `bigint not null default 0` | `check (>= 0)`. Discount on the whole receipt (0010); a discount under one item is already in that item's total |
| `image_path` | `text null` | Path in the private `receipts` Storage bucket |
| `ai_model` | `text null` | Which model read it (for the report / debugging) |
| `shared_label` | `text null` | "Ortak kısım adı" (0022), 1–40 chars, only when there are Ortak items. Hesap defteri shows "BİM (label)" |
| `created_at` | `timestamptz` | |

- Index: `(user_id, purchased_at desc)`.
- `id` is made by the app (UUID v4), because the photo is uploaded to `{user_id}/{id}.jpg`
  before the row exists. Rows are saved only through `save_receipt` (see Functions).
- What was paid = sum of the items − `discount_kurus`. If the user accepted items that don't add
  up to the printed total, `total_kurus` still keeps the printed value.
- One receipt creates **one or two expenses**, both with this `receipt_id`:
  a personal expense for the "Ben" items and a group expense for the "Ortak" items
  (one of them is skipped if it would be ₺0).

### receipt_items
| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `receipt_id` | `uuid not null` | FK → `receipts` on delete cascade |
| `position` | `smallint not null` | Order on the receipt |
| `name` | `text not null` | As read, e.g. "Süt 1L" |
| `normalized_name` | `text null` | Lowercased, cleaned name, for price comparison later |
| `quantity` | `numeric(10,3) null` | Not money |
| `total_kurus` | `bigint not null` | `check (>= 0)` |
| `category_id` | `uuid not null` | FK → `categories` on delete restrict |
| `is_shared` | `boolean not null default false` | "Ben / Ortak" on ScanResult |
| `shared_with` | `uuid[] null` | 0019: who a shared item is for ("Kişi…"); null = the old behaviour (Ortak split equally). Only with `is_shared` and at least one id |

- Unique: `(receipt_id, position)`. Index: `(normalized_name)`.
- Price comparison (optional feature) needs no new table: `normalized_name` + `receipts.merchant_name` + `purchased_at`.

### bills
| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid not null` | FK → `profiles`. Who created it |
| `group_id` | `uuid null` | FK → `groups` on delete cascade. Null = personal |
| `type` | `bill_type not null` | |
| `amount_kurus` | `bigint not null` | `check (> 0)` |
| `due_date` | `date not null` | |
| `paid_at` | `timestamptz null` | Null while unpaid |
| `paid_by` | `uuid null` | FK → `profiles`. Who paid (matters for group bills) |
| `company` | `text null` | 0015. A scanned bill's provider ("CK Enerji"). At most 60 characters, never 6+ digits in a row (no abone/tesisat/ID number) |
| `period_month` | `date null` | 0015. The month a scanned bill is for, always the 1st |
| `image_path` | `text null` | 0015. A scanned bill's photo in the private `receipts` bucket; must be in the creator's folder |
| `created_at`, `updated_at` | `timestamptz` | |

- Check: a `paid_by` needs a `paid_at` (not the reverse, because `paid_by` is set to null if that
  user deletes their account).
- Indexes: `(user_id, due_date)`, `(group_id, due_date)`.
- Scanned bills (task 32): the app warns before saving a second bill with the same type, company,
  period and amount. Only the creator changes company, period or photo (`guard_bill_update`).
  A bill never stores a subscriber / installation number, address, name or ID number (KVKK).
- Paying a group bill creates a group expense (paid by `paid_by`, split equally); paying a
  personal bill creates a personal expense. "Geri al" deletes that expense again.

### recurring_expenses
| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid not null` | FK → `profiles` |
| `group_id` | `uuid null` | FK → `groups` on delete cascade |
| `payer_id` | `uuid null` | FK → `profiles` on delete set null (0012). Who pays a group item every month; null for personal items (`check (payer_id is null or group_id is not null)`) |
| `title` | `text not null` | e.g. "Kira" |
| `amount_kurus` | `bigint not null` | `check (> 0)` |
| `day_of_month` | `smallint not null` | `check (between 1 and 31)`; short months use the last day |
| `category_id` | `uuid not null` | FK → `categories` |
| `starts_on` | `date not null` | No expenses are created for months before this |
| `is_active` | `boolean not null default true` | Stopping rent keeps old expenses |
| `created_at`, `updated_at` | `timestamptz` | |

- Index: `(user_id)`, `(group_id)`, `(payer_id)`.
- A group item (shared rent, 0012) is created, edited and stopped only by the group **owner**;
  its payer must be a current member. Each month it becomes a group expense paid by the payer
  (`record_group_recurring`). If the payer leaves, the item is skipped until the owner picks a
  new payer.

### budgets, budget_categories (0020, replaced `budget_limits`)
One limit = one amount for one or more categories.

| `budgets` column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid` | FK → `profiles` on delete cascade |
| `name` | `text null` | 1–40 chars; null → the app shows "Market + Yeme-İçme" |
| `limit_kurus` | `bigint not null` | `check (> 0)` |
| `created_at`, `updated_at` | `timestamptz` | |

| `budget_categories` column | Type | Notes |
|---|---|---|
| `budget_id`, `user_id` | `uuid` | FK → `budgets (id, user_id)` on delete cascade |
| `category_id` | `uuid` | FK → `categories` on delete cascade |

- PK `(user_id, category_id)`: a category is in at most ONE of a user's limits.
- Written only through `save_budget()`. The same limit applies every month (no `month` column).

### groups
| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `name` | `text not null` | e.g. "Kuzeykent Evi" |
| `invite_code` | `text not null unique` | 6 characters, generated by the database, no confusing letters (0/O, 1/I) |
| `created_by` | `uuid null` | FK → `profiles` on delete set null |
| `closed_at` | `timestamptz null` | Set when the last member leaves; a closed group can't be joined |
| `created_at`, `updated_at` | `timestamptz` | |

### group_members
| Column | Type | Notes |
|---|---|---|
| `group_id` | `uuid` | FK → `groups` on delete cascade |
| `user_id` | `uuid` | FK → `profiles` on delete cascade |
| `role` | `group_role not null default 'member'` | The creator is `owner` |
| `joined_at` | `timestamptz not null default now()` | |
| `left_at` | `timestamptz null` | Set when a member leaves; the row is kept so old expenses and balances stay correct |

- PK: `(group_id, user_id)`. Index: `(user_id)`.
- "Current member" always means `left_at is null`.

### settlements
"Hesaplaşma → Ödendi": a member paid back another member.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `group_id` | `uuid not null` | FK → `groups` on delete cascade |
| `from_user_id` | `uuid not null` | Who paid back (the debtor) |
| `to_user_id` | `uuid not null` | Who received it |
| `amount_kurus` | `bigint not null` | `check (> 0)` |
| `settled_at` | `timestamptz not null default now()` | |
| `created_by` | `uuid null` | FK → `profiles` on delete set null |
| `created_at` | `timestamptz` | |

- Check: `from_user_id <> to_user_id`. Index: `(group_id)`.
- Line links (0022, Hesap defteri): `expense_id` (FK → expenses **on delete cascade**) +
  `line_part` (`'all'` | `'ortak'` | a receipt item id), or `ledger_entry_id` (FK →
  ledger_entries on delete restrict). A linked settlement = "this line is paid"; it is made and
  removed only by `set_line_paid`. Since 0026 there is no insert policy at all, so nobody can
  record a payment for themselves. Unique:
  `(expense_id, line_part, from_user_id)` and `(ledger_entry_id)`. Old unlinked rows show as
  "Ödeme" lines.

### ledger_entries (0022)
Manual Hesap defteri lines ("+ Satır ekle") between two members.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `group_id` | `uuid not null` | FK → `groups` on delete cascade |
| `created_by` | `uuid not null` | One of the two people |
| `creditor_id` / `debtor_id` | `uuid not null` | Who is owed / who owes; different |
| `amount_kurus` | `bigint not null` | `check (> 0)` |
| `note` | `text not null` | ≤ 200 chars, any language |
| `entry_date` | `date not null` | |
| `approval`, `reject_reason`, `approval_at` | as on `expenses` | 0024 / 0025: pending for the other party after every insert or edit |
| `created_at`, `updated_at` | `timestamptz` | |

- RLS: group members read; writes only through `save_ledger_entry` / `delete_ledger_entry`
  (creator only, while unpaid).

### bank_transactions
Bank SMS / notifications parsed **on the device**. Only the parsed fields are stored, never the raw message.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid not null` | FK → `profiles` on delete cascade |
| `bank_name` | `text not null` | "Ziraat Bankası", "Banka" when unknown; ≤ 40 characters |
| `merchant_raw` | `text not null` | e.g. "KENT KART ISLETME", as the bank writes it; ≤ 60 characters, never 6+ digits in a row (0017) |
| `amount_kurus` | `bigint not null` | `check (> 0)` |
| `occurred_at` | `timestamptz not null` | From the SMS text, or the SMS time |
| `fingerprint` | `text not null` | bank \| kind \| merchant \| amount \| minute when the SMS text has a date; kind \| merchant \| amount \| **day** when it has none (task 37), built on the device (0017; was `message_hash`). Nothing secret in it |
| `kind` | `text not null default 'purchase'` | `purchase` or `online_otp` (an online-payment code SMS: the payment may still fail) (0017) |
| `status` | `bank_tx_status not null default 'pending'` | |
| `expense_id` | `uuid null` | FK → `expenses` on delete set null |
| `created_at`, `updated_at` | `timestamptz` | |

- Unique: `(user_id, fingerprint)`: the same SMS is never processed twice, even after Yoksay.
- `card_last4` was dropped in 0017: card digits are never stored. Rules and privacy: `docs/bank-sms.md`.
- Index: `(user_id, occurred_at desc)`.
- Status meaning:
  - `added`: a new expense with `source = 'bank'` was created (`expense_id` points to it).
  - `merged`: "Aynı harcama, birleştir". `expense_id` points to the existing receipt expense; no new expense.
  - `ignored`: the user dismissed it.

### shopping_list_items
Optional "Alışveriş listesi" on GroupDetail.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `group_id` | `uuid not null` | FK → `groups` on delete cascade |
| `name` | `text not null` | |
| `added_by` | `uuid not null` | FK → `profiles` |
| `is_done` | `boolean not null default false` | |
| `done_by` | `uuid null` | FK → `profiles` |
| `created_at`, `updated_at` | `timestamptz` | |

- Index: `(group_id)`.

### ai_insights
Cached "AI yorumları" for the monthly Report, generated once per month (regenerated on request).

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid not null` | FK → `profiles` on delete cascade |
| `month` | `date not null` | 1st of the month |
| `kind` | `text not null` | `trend`, `saving`, `forecast` |
| `position` | `smallint not null` | Display order |
| `title` | `text` | The bold first words ("Kafe harcaman arttı."), at most 60 characters (0016) |
| `text` | `text not null` | Turkish sentences shown on Report, at most 300 characters (0016) |
| `created_at` | `timestamptz` | |

- Unique: `(user_id, month, position)`. Regenerating deletes the month's rows and inserts new ones.
- Written only through `save_ai_report` (0016), by the `monthly-report` Edge Function acting as
  the user. Every number in the text comes from the user's own totals (the function checks it).

### ai_report_runs
One row per AI report generation (migration 0016): the daily limit of 3 per user (the first
"AI raporu oluştur" and every "Yenile" together). A failed generation is refunded (0018).

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid not null` | FK → `profiles` on delete cascade |
| `month` | `date not null` | The report's month, 1st of the month |
| `created_at` | `timestamptz` | Counted from midnight in Turkey |
| `refunded_at` | `timestamptz null` | Set by `refund_ai_report_run` when the model failed (0018): not counted |
| `saved_at` | `timestamptz null` | Set by `save_ai_report` (0026): a saved run can't be refunded or used again |

- Written only by `claim_ai_report_run`, `refund_ai_report_run` and `save_ai_report`. The resets don't delete it, so resetting can't get
  around the limit.

### receipt_scans
One row per scan attempt (migration 0010), written by the `scan-receipt` Edge Function **as the
user**, only through `claim_receipt_scan` / `finish_receipt_scan` (0026). Used for the daily scan limit and for the report's numbers (success rate, time, tokens).

| Column | Type | Notes |
|---|---|---|
| `id` | `bigint` identity PK | |
| `user_id` | `uuid not null default auth.uid()` | FK → `profiles` on delete cascade |
| `created_at` | `timestamptz` | |
| `image_path` | `text not null` | The photo that was read |
| `model` | `text not null` | e.g. `gemini-3.5-flash-lite` |
| `status` | `text not null` | `pending` (claimed, the model is working or the function crashed; 0026), `ok`, `unreadable`, `not_receipt`, `failed` (model error, timeout, invalid answer) |
| `duration_ms`, `input_tokens`, `output_tokens` | `integer null` | |
| `error` | `text null` | Short reason when `failed` |

- Index: `(user_id, created_at desc)`.
- No write policies, so a user can't reset the daily limit by deleting rows.

### Storage
- Bucket `receipts`, **private**. Path: `{user_id}/{receipt_id}.jpg`.
  Only the owner can upload, read and delete files in their own `{user_id}/` folder. A path with
  `..` is refused (0026), also in `receipts.image_path` and `bills.image_path`.

### Views
- **`group_balances`** — one row per (group, member):
  `net = paid − owed + settlements sent − settlements received + ledger lent − ledger borrowed`
  (ledger_entries from 0022), where
  `paid` = sum of `amount_kurus` of the group's expenses the member paid,
  `owed` = sum of the member's `share_kurus`.
  Positive = others owe this member ("Sana borçlu ₺415"); negative = this member owes.
  The sum of `net` over a group is always 0. Since 0022 the app shows pair balances per
  member (`my_pair_balances`) instead of simplified transfers.
- **`monthly_category_totals`** — the caller's totals per (month, category), used by Report and Budget.
  Months are counted in Turkey time (`Europe/Istanbul`), so an expense at 01:00 on the 1st belongs to the new month.
  - Personal expenses count in full.
  - Group expenses count only the user's `share_kurus` (this fixes the current "shared expenses
    count in full toward the budget" limitation).
  - Expenses from a receipt are split across their items' categories (0013, task 30). Only the
    items of the expense's side count (Ben items for the personal expense, Ortak items for the
    group one). The receipt discount comes off the **largest** category (ties by key,
    `collate "C"`); if it is bigger, the rest comes off the next one, never below 0. For a group
    expense the parts are scaled to the user's share (rounded down) and the leftover kuruş go to
    the largest category, so totals always match. Expenses without items count under their own
    category. The app computes the same numbers (`receiptCategoryParts`).

### Functions
All security definer functions set `search_path = ''` and check `auth.uid()` first.

- **`is_group_member(group_id)`**, **`is_group_owner(group_id)`** → boolean, for the caller. Used by RLS.
- **RLS lookup helpers** (migration 0007), boolean, for the caller:
  `can_read_expense(expense_id)`, `owns_receipt(receipt_id)`, `can_read_receipt(receipt_id)`,
  `is_own_personal_bill(bill_id)`, `is_own_personal_recurring(recurring_id)`.
  Each repeats an RLS rule inside a security definer function, so policies don't read other
  RLS tables directly (see §3, "No policy loops").
- **`generate_invite_code()`** → 6 characters from cryptographic random bytes; the default of `groups.invite_code`.
- **`create_group(name)`** → `group_id`. Creates the group and adds the caller as `owner`, in one transaction.
- **`join_group(invite_code)`** → `group_id`. Security definer, because a non-member cannot
  read `groups` yet. Adds the caller as a member (or re-activates them if they left before).
  Closed groups can't be joined.
- **`leave_group(group_id)`**: refused while the caller's `net_kurus` in `group_balances` isn't 0
  (`settle_before_leaving`, migration 0011), so nobody leaves with an open debt. Then sets the caller's `left_at`. If the caller was the owner, ownership
  moves to the **longest-standing current member** (earliest `joined_at`). If the caller was the
  last member, the group is **closed** (`groups.closed_at` is set; data is kept, nobody can join).
- **`remove_member(group_id, user_id)`**: the owner removes another current member. The invite code
  changes (0026), so the old one no longer works.
- **`group_member_profiles(group_id default null)`** → `group_id, user_id, display_name, role, left_at`
  of the members of the caller's groups: current ones (`left_at` null) and, since 0011, members who
  left, so a removed member who still owes keeps a name in "Hesaplaşma". This is how the app gets co-members' names:
  `profiles` itself is owner-only, because a row rule can't hide single columns and
  `monthly_income_kurus` must stay private.
- **`add_group_expense(...)`** → `expense_id`. Inserts the expense and its shares in one
  transaction. Split rule: **equal** between current members; leftover kuruş go to the payer
  (₺100,00 / 3 → payer 3334, the others 3333 each). Used for manual shared expenses, bank
  expenses and the equally split part of a receipt. Since 0026 it refuses a bill or recurring id
  (`bill_or_recurring_not_allowed`), because those expenses skip approval.
- **`create_group_expense(...)`** (0026): the body of `add_group_expense`, plus a bill id. Private: no
  client role may run it; `add_group_expense` and `mark_bill_paid` call it.
- **Locking (0026):** every function that moves a group's balance locks the `groups` row first and
  checks membership after it, so nobody can leave or be removed between the check and the write.
- **`handle_new_user()`** trigger on `auth.users` → creates the `profiles` row.
- **`mark_bill_paid(bill_id, title, badge)`** → `expense_id` and **`undo_bill_paid(bill_id)`**
  (migration 0009): the bill update and its expense in one transaction, so a paid bill never
  lacks its expense. Security **definer** since 0026, with the "bills: read" rule checked by hand
  (`bill_not_found`); these are the only way to change a bill's paid state.
  Paying twice returns the same expense. Since 0011 a group bill creates a group expense through
  `create_group_expense` (paid by the caller, equal split), and only whoever paid it can undo it
  (`only_payer_can_undo`). If the payer is also the person who added the bill, the other members
  must approve their shares (0026); otherwise it counts at once.
- **`save_receipt(id, merchant, badge, purchased_at, total, discount, image_path, ai_model, items jsonb, group_id default null)`**
  → `expense_id` (migration 0010; `group_id` since 0011). Saves the reviewed receipt, its items, the
  personal expense ("Ben" items) and, with a `group_id`, the group expense ("Ortak" items, through
  `add_group_expense`) in one transaction (decision 2). Each is skipped when ₺0. Returns the personal
  expense, or the group one when every item is "Ortak". Security **definer** since 0026 (receipt
  items have no write policies); it checks the caller, the group and the photo folder itself.
  - Discount: split between the two sides in proportion to their item totals (rounded down);
    the leftover kuruş goes to the side with the larger total ("Ben" on a tie).
  - Each expense: title = merchant, amount = that side's items − its discount, category = that
    side's most expensive item (ties: the earlier item), `source 'receipt'`.
  - The app computes the same numbers with `splitReceipt` for display.
  - Saving the same id again returns the same expense, so a retry after a lost answer is safe.
  - Rejected: "Ortak" items without a group (`shared_items_need_group`), a group the caller isn't
    in (`not_a_member`), a photo outside the caller's folder, unknown category keys, no items, a
    ₺0 total.
- **`receipt_scans_today()`** → the caller's scan attempts since midnight in Turkey (0010).
- **`claim_receipt_scan(image_path, model, limit default 30)`** (0026) → the scan's id. Counts the
  scan **before** the model is asked, or raises `scan_daily_limit`. An advisory lock per user stops
  parallel calls from passing together. **`finish_receipt_scan(id, status, duration_ms, …)`** writes
  the result, once, only on the caller's own `pending` scan (`scan_not_found`).
- **Edge Function `scan-receipt`** (`supabase/functions/scan-receipt/`): reads a photo from the
  `receipts` bucket as the caller, claims a scan, asks the vision model, returns the receipt as
  kuruş and finishes the `receipt_scans` row. It saves nothing else; the app calls `save_receipt` after the user's review.
  Details and error codes: `supabase/README.md`.
- **Personal recurring expenses** need no function: the app inserts this month's missing ones
  with upsert "ignore duplicates" on the plain unique constraint `(recurring_id, recurring_month)`.
- **`record_group_recurring()`** → number of expenses recorded (migration 0012). Records this
  month's expense of every due group recurring item (rent) of the caller's current groups, as a
  group expense **paid by the item's payer** (`user_id = payer_id`) and split equally between the
  members who are current at that moment (leftover kuruş to the payer, the same rule as
  `add_group_expense`). Any member may call it; whoever opens the app first records the month.
  The month and day come from Turkey time on the server, not from the phone. A lock on the group
  and `on conflict (recurring_id, recurring_month) do nothing` make a second recording
  impossible. Items whose payer isn't a current member are skipped. Security **definer**,
  because the expense row belongs to the payer, which the expenses insert policy only allows for
  yourself; it checks membership itself.
- **`reset_personal_data()`** → `text[]`, the photo paths to delete (migration 0014, "Harcamalarımı
  sıfırla"). Deletes the caller's personal expenses, bills and recurring items (`group_id is
  null`), budget limits, bank transactions, AI insights and receipts; sets the income to 0. The
  account, name, settings and `receipt_scans` stay, and so does all group data. A receipt linked
  to a group expense is kept: its Ben items go, `total_kurus` becomes the group expense's amount
  and `discount_kurus` the Ortak side's part; its photo stays. The app deletes the returned
  photos through the Storage API as the user (SQL can't delete Storage files).
- **`reset_everything()`** → `text[]` (migration 0014, "Her şeyi sıfırla"). Locks the caller's
  groups; refused while the caller's balance in any of them isn't 0 (`settle_before_reset`, the
  first such group's name in the error detail). Otherwise runs `reset_personal_data()` and then
  `leave_group` for every group, in one transaction. Both functions are security **definer**,
  take no user parameter and touch only `auth.uid()`'s rows; only `authenticated` may run them.
- **`save_bank_expense(tx_id, title, category_id, group_id default null)`** (migration 0017) →
  expense id. Kaydet on BankAlert: the personal expense (`source = 'bank'`, the transaction's
  amount and time), or a group expense through `add_group_expense`, and the transaction's
  `added` status + `expense_id`, in one transaction. An already `added` transaction returns its
  expense (safe to retry). Security **invoker**: RLS applies, so only your own transactions.
- **`claim_ai_report_run(month)`** (migration 0016, changed in 0018) → counts one AI report
  generation for the caller, or raises `ai_report_daily_limit` when 3 unrefunded runs were made
  today (Turkey time), or 6 attempts in total (refunded ones too, so failures can't call the
  model without limit); `bad_month` for a day other than the 1st or a future month. An advisory
  lock per user stops two parallel calls from both passing. The Edge Function calls it **before**
  Gemini.
- **`refund_ai_report_run(month)`** (0018) → boolean. Called by the Edge Function when Gemini
  failed or timed out (`model_failed` / `model_timeout`): marks the caller's newest unrefunded
  run for that month from the last 10 minutes as refunded, so it doesn't count toward the 3.
  Does nothing (false) for a run that was saved (`saved_at`, 0026), so a successful report can't be
  refunded, not even after a data reset.
- **`save_ai_report(month, insights jsonb)`** (0016, changed in 0018) → replaces the caller's
  cards of that month (1–4 items `{kind, title, text}`). Refused (`ai_report_not_claimed`)
  without an unrefunded, unsaved claim for the same month in the last 10 minutes. All three are security
  **definer** (the tables have no write policies), take no user parameter and touch only
  `auth.uid()`'s rows; only `authenticated` may run them.
- **`delete_expense(expense_id)`** (migration 0018) → `text`, a receipt photo path to delete, or
  null. Sil in Geçmiş / the expense detail / the receipt detail. Refused: `expense_not_found`,
  `not_expense_payer` (only the payer or the person who entered it, `created_by`, since 0023),
  `bill_expense_use_undo` (a paid bill: Faturalar's "Geri al"), `recurring_expense_cannot_delete`.
  A receipt expense: if the receipt's other side (Ben / Ortak) still exists, only this side's
  items go and the receipt keeps the other side's total and discount (same formula as
  `reset_personal_data`) and its photo; otherwise the receipt goes too (items by cascade) and
  its photo path is returned. Shares go by cascade, so balances follow. Security **definer** since
  0026; it finds only expenses the caller can read. Editing a personal expense is a plain
  update through the "creator updates" policy.
- **Guard triggers** for rules RLS can't express (it works on whole rows, not columns):
  `guard_expense_update` (owner, group and the receipt / bill / recurring links never change; a
  group expense's amount never changes), `guard_bill_update` (only the creator edits; the paid
  fields change only through the two functions and the amount is fixed while paid, 0026),
  `guard_recurring_update` (0012: creator and group never change) and
  `guard_shopping_item_update` (0026: group and `added_by` never change).
- **`set_updated_at()`** trigger → keeps `updated_at` current.
- **Hesap defteri (0022):**
  - `group_ledger(group_id, other)` (invoker): every line between me and `other`. One line per
    non-receipt group expense (`e:<id>:all`); a receipt gives an `ortak` line and one line per
    "Kişi…" item. The amounts split the stored share (`floor(share × w / W)`, leftover to the
    largest part) so they add up exactly. Also manual lines (`m:<id>`) and old settlements
    (`p:<id>`, "Ödeme"). `paid` = a linked settlement exists.
  - `my_pair_balances(group_id)`: per other member, + they owe me / − I owe them. The sum equals
    my `group_balances` net.
  - `set_line_paid(group_id, other, line_key, paid)` (definer): only the line's creditor
    (`not_creditor`); inserts or deletes the linked settlement.
  - `save_ledger_entry(...)` / `delete_ledger_entry(id)` (definer): `not_entry_creator`,
    `line_paid`, `member_not_in_group`.
  - `save_receipt` gets `p_shared_label`.
- **Approval (0024, times in 0025, bill rule in 0026):** an entry someone else creates about me
  counts only after I approve it. Only approved parts count in `group_balances`,
  `my_pair_balances` and `monthly_category_totals`.
  - Triggers set the starting state: `expense_approval_on_insert` (a group expense entered by
    someone other than its payer waits for the payer), `share_approval_on_insert` (a share > 0
    waits for its debtor, except the payer's and the creator's; not for shared recurring items,
    and a bill only when its payer also added the bill, 0026), `ledger_approval_on_write` (a manual
    line waits for the other party after every insert or edit).
  - `my_approvals()` (invoker): what waits for me (incoming) and what I entered that waits or was
    rejected (outgoing); returns the expense's `bill_id` since 0027.
  - `respond_approval(kind, id, approve, reason default null)` (definer): only my own part.
  - `resubmit_expense(id)` (definer): the creator sends a rejected expense again.
  - `has_pending_approvals(group_id, user)` (definer, not callable by the app): `leave_group` and
    `reset_everything` refuse while something is pending (`pending_approvals_before_leaving`).
  - `set_line_paid` refuses a line that isn't approved; `guard_expense_update` keeps the approval
    columns out of the client's reach.
- **Notifications (0025):** `my_notifications()` (invoker): the events of the last 30 days in my
  current groups (approval pending / approved / rejected, line paid, member joined / left).
  `mark_notifications_seen()` (invoker) sets `profiles.notifications_seen_at` to the server's
  time. Bills, rent, bank SMS and budget rows are worked out in the app.

## 2. ER diagram

```mermaid
erDiagram
    profiles ||--o{ categories : "creates custom"
    profiles ||--o{ expenses : "pays"
    profiles ||--o{ expense_shares : "owes"
    profiles ||--o{ receipts : "scans"
    profiles ||--o{ bills : "creates"
    profiles ||--o{ recurring_expenses : "creates"
    profiles ||--o{ recurring_expenses : "pays (group)"
    profiles ||--o{ budgets : "sets"
    budgets ||--|{ budget_categories : "covers"
    profiles ||--o{ group_members : "is"
    profiles ||--o{ bank_transactions : "receives"
    profiles ||--o{ ai_insights : "gets"
    groups ||--o{ group_members : "has"
    groups ||--o{ expenses : "shares"
    groups ||--o{ bills : "shares"
    groups ||--o{ recurring_expenses : "shares"
    groups ||--o{ settlements : "records"
    groups ||--o{ shopping_list_items : "lists"
    categories ||--o{ expenses : "classifies"
    categories ||--o{ receipt_items : "classifies"
    categories ||--o{ budget_categories : "limits"
    categories ||--o{ recurring_expenses : "classifies"
    expenses ||--o{ expense_shares : "split into"
    receipts ||--|{ receipt_items : "contains"
    receipts ||--o{ expenses : "creates"
    bills |o--o| expenses : "paid as"
    recurring_expenses ||--o{ expenses : "generates"
    expenses |o--o{ bank_transactions : "matched by"
    groups ||--o{ ledger_entries : "has"
    expenses |o--o{ settlements : "line paid"
    ledger_entries |o--o| settlements : "line paid"
    profiles ||--o{ receipt_scans : "scans"
    profiles ||--o{ ai_report_runs : "runs"

    profiles {
        uuid id PK
        text display_name
        bigint monthly_income_kurus
        boolean bill_reminders_enabled
        boolean bank_reading_enabled
        smallint reminder_days_before
        smallint reminder_every_days
        smallint_array reminder_times
        timestamptz notifications_seen_at
        text language
    }
    categories {
        uuid id PK
        uuid user_id FK
        text key UK
        text name
    }
    expenses {
        uuid id PK
        uuid user_id FK
        uuid group_id FK
        uuid category_id FK
        bigint amount_kurus
        timestamptz spent_at
        expense_source source
        uuid receipt_id FK
        uuid bill_id FK
        uuid recurring_id FK
        date recurring_month
        uuid created_by FK
        text approval
    }
    expense_shares {
        uuid expense_id PK
        uuid user_id PK
        bigint share_kurus
        text approval
    }
    receipts {
        uuid id PK
        uuid user_id FK
        text merchant_name
        timestamptz purchased_at
        bigint total_kurus
        bigint discount_kurus
        text image_path
    }
    receipt_scans {
        bigint id PK
        uuid user_id FK
        text model
        text status
    }
    receipt_items {
        uuid id PK
        uuid receipt_id FK
        uuid category_id FK
        text name
        bigint total_kurus
        boolean is_shared
        uuid_array shared_with
    }
    bills {
        uuid id PK
        uuid user_id FK
        uuid group_id FK
        bill_type type
        bigint amount_kurus
        date due_date
        timestamptz paid_at
        uuid paid_by FK
    }
    recurring_expenses {
        uuid id PK
        uuid user_id FK
        uuid group_id FK
        uuid payer_id FK
        uuid category_id FK
        bigint amount_kurus
        smallint day_of_month
    }
    budgets {
        uuid id PK
        uuid user_id FK
        text name
        bigint limit_kurus
    }
    budget_categories {
        uuid user_id PK
        uuid category_id PK
        uuid budget_id FK
    }
    groups {
        uuid id PK
        text name
        text invite_code UK
        uuid created_by FK
        timestamptz closed_at
    }
    group_members {
        uuid group_id PK
        uuid user_id PK
        group_role role
        timestamptz left_at
    }
    settlements {
        uuid id PK
        uuid group_id FK
        uuid from_user_id FK
        uuid to_user_id FK
        bigint amount_kurus
        uuid expense_id FK
        uuid ledger_entry_id FK
    }
    ledger_entries {
        uuid id PK
        uuid group_id FK
        uuid creditor_id FK
        uuid debtor_id FK
        bigint amount_kurus
        text approval
    }
    ai_report_runs {
        uuid id PK
        uuid user_id FK
        date month
        timestamptz refunded_at
        timestamptz saved_at
    }
    bank_transactions {
        uuid id PK
        uuid user_id FK
        bigint amount_kurus
        text merchant_raw
        timestamptz occurred_at
        text fingerprint
        text kind
        bank_tx_status status
        uuid expense_id FK
    }
    shopping_list_items {
        uuid id PK
        uuid group_id FK
        text name
        boolean is_done
    }
    ai_insights {
        uuid id PK
        uuid user_id FK
        date month
        text text
    }
```

`settlements` → `profiles` (from/to) and `shopping_list_items` → `profiles` (added_by) are left out
of the diagram to keep it readable; they are listed in section 1.

## 3. Row Level Security (plain words)

RLS is **on for every table**. Without a matching rule, nothing is allowed.
"Member" always means a current member (`left_at is null`). Someone who leaves a group
can no longer see its data.

**No policy loops.** When Postgres plans a query it expands the policies of every table those
policies read. If table X's policy reads Y and Y's policy reads X, every such query fails with
"infinite recursion detected in policy". This happened for `expenses → receipts → expenses`
(found by `supabase/tests/rls_check.sql`, fixed in migration 0007). Rule: a policy may read
another table directly only if that table's own policies read no other table (today:
`categories`, `group_members`). Everything else goes through a security definer helper
(`is_group_member`, `can_read_expense`, `owns_receipt`, `can_read_receipt`, …).

**Own columns first.** With `INSERT … RETURNING` (what supabase_flutter's `.insert().select()`
sends), Postgres also requires the new row to pass the SELECT policy. A helper that looks the
row up by its own id can't see it yet (it sees the data from before the statement), so a read
policy must decide the owner case from the row's own columns, e.g.
`user_id = auth.uid() or can_read_receipt(id)` (migration 0008). Helpers may look up parent or
other rows (an item's receipt, a share's expense), because those already exist.
Limitation: inserting a receipt and its items in one statement (a data-modifying CTE) would
fail for the items; the app saves the receipt first, then the items.

| Table | Read | Create | Change | Delete |
|---|---|---|---|---|
| `profiles` | Own row only. Co-members' names come from `group_member_profiles()` | Only by the sign-up trigger | Own row | Never (deleting the auth user cascades) |
| `categories` | Built-ins: every signed-in user. Custom: owner only | Only through `save_category` (custom, as yourself) | Only through `save_category`; built-ins never | Only through `delete_category` (own custom; its rows move to Diğer) |
| `expenses` (personal) | Owner | As yourself, without a bill (0026) | Owner, not the links (0026) | Owner (hard delete), not a bill's or a recurring item's (0026) |
| `expenses` (group) | Any member of the group | Only through `add_group_expense`, as yourself, into a group you belong to | Creator only (title, note, category; not the amount or the links, enforced by a trigger because RLS can't limit columns) | Payer or creator (hard delete; shares go with it), not a bill's or a recurring item's (0026) |
| `expense_shares` | Whoever can read the parent expense | Only through `add_group_expense` | Never | With the parent expense |
| `receipts`, `receipt_items` | Owner. Members of a group can read the items of a receipt linked to one of the group's expenses | `receipts`: owner (the app uses `save_receipt`). `receipt_items`: only through `save_receipt` (0026) | `receipts`: owner, `purchased_at` only. `receipt_items`: never (0026) | Only through `delete_expense` / the resets (0026) |
| `receipt_scans` | Owner | Only through `claim_receipt_scan` (0026) | Only through `finish_receipt_scan` (0026) | Never |
| `bills`, `recurring_expenses` (personal) | Owner | As yourself (bills: unpaid) | Owner (bills: paid state only through the functions, 0026) | Owner (bills: only while unpaid, 0026) |
| `bills` (group) | Any member | Any member, as yourself, unpaid (0026) | Any member can pay it (`mark_bill_paid`); other changes creator only | Creator only, while unpaid (0026) |
| `recurring_expenses` (group) | Any member | Group owner only, with a current member as payer (0012) | Group owner only; the payer must be a current member unless the item is being stopped | Group owner only |
| `budgets`, `budget_categories` | Owner | Only through `save_budget` | Only through `save_budget` | Owner (`budgets`; its categories go with it) |
| `groups` | Members | Through `create_group` | Owner, `name` column only | Never (0026); it closes when the last member leaves |
| `group_members` | Members of the same group | Only through `create_group` / `join_group` | Only through `leave_group` (yourself) / `remove_member` (owner), so nobody can make themselves owner | Never (soft leave instead) |
| `settlements` | Members | Only through `set_line_paid`, by the person who is owed (0026) | Never | Creator only (undo) |
| `bank_transactions` | Owner | As yourself | Owner (status, `expense_id`) | Owner |
| `shopping_list_items` | Members | Any member, as yourself | Any member, not the group or `added_by` (0026) | Any member |
| `ai_insights` | Owner | Only through `save_ai_report` (0016) | Never | Only through `save_ai_report` / the resets |
| `ledger_entries` | Members | Only through `save_ledger_entry` (0022) | Only through `save_ledger_entry` (creator, while unpaid; back to pending) / `respond_approval` (the other party) | Only through `delete_ledger_entry` (creator, while unpaid) |
| `ai_report_runs` | Owner | Only through `claim_ai_report_run` (0016) | Only through `refund_ai_report_run` (0018) / `save_ai_report` (0026) | Never (account deletion only) |
| Storage `receipts` | Owner's own folder | Owner's own folder | — | Owner's own folder |

## 4. Riverpod providers → tables

Each repository is an abstract class with a Supabase implementation and an in-memory fake for
tests. The table lists what the Supabase implementation reads and writes (`.from()`, `.rpc()`,
Storage, `functions.invoke()`).

| Provider(s) | Repository | Tables, views, functions |
|---|---|---|
| `authProvider`, `userSessionProvider` | `features/auth/data/supabase_auth_repository.dart` | Supabase Auth (sign-up with `display_name` metadata → `handle_new_user` → `profiles`; 6-digit email code) |
| `profileProvider` (+ derived `displayNameProvider`, `monthlyIncomeProvider`, `bankReadingEnabledProvider`, `billRemindersProvider`, `reminderSettingsProvider`, `notificationsSeenAtProvider`) | `features/profile/data/profile_repository.dart` | `profiles` |
| `appLanguageProvider` | `profile_repository.dart` + `core/l10n/language_store.dart` | `profiles.language`, and the phone's SharedPreferences |
| `dataResetRepositoryProvider` | `features/profile/data/data_reset_repository.dart` | `reset_personal_data()`, `reset_everything()`, Storage `receipts` (deletes the returned photos) |
| `expensesProvider`, `loadedExpensesProvider` | `features/expenses/data/expense_repository.dart` | `expenses` (embeds `categories`, `bills(type)`, `receipts(receipt_items)`, my `expense_shares` row), `add_group_expense()`, `add_group_expense_shares()`, `delete_expense()`, `record_group_recurring()`, Storage `receipts` |
| `billsProvider`, `recurringExpensesProvider` | `features/bills/data/bills_repository.dart` | `bills`, `recurring_expenses`, `mark_bill_paid()`, `undo_bill_paid()` |
| `budgetLimitsProvider`, `loadedBudgetLimitsProvider` | `features/budget/data/budget_repository.dart` | `budgets` (embeds `budget_categories(categories)`), `save_budget()` |
| `customCategoriesProvider` | `features/categories/data/category_repository.dart` | `categories`, `expenses` (how many use a category), `save_category()`, `delete_category()` |
| (category lookup) | `core/data/category_lookup.dart` | `categories` (key → id) |
| `myGroupsProvider`, `pairBalancesProvider`, `ledgerProvider`, `approvalsProvider` | `features/groups/data/groups_repository.dart` | `groups`, `expenses`, `group_balances`, `group_member_profiles()`, `create_group()`, `join_group()`, `leave_group()`, `remove_member()`, `my_pair_balances()`, `group_ledger()`, `set_line_paid()`, `save_ledger_entry()`, `delete_ledger_entry()`, `my_approvals()`, `respond_approval()`, `resubmit_expense()` |
| `scanControllerProvider`, `savedReceiptProvider`, `receiptPhotoUrlProvider` | `features/scan/data/receipt_repository.dart` | Storage `receipts` (upload, signed URL, download, delete), Edge Function `scan-receipt`, `receipts`, `save_receipt()` |
| `bankTransactionsProvider`, `pendingBankCountProvider` | `features/bank/data/bank_repository.dart` | `bank_transactions`, `save_bank_expense()` |
| `monthReportProvider`, `aiReportProvider` | `features/report/data/report_repository.dart` | `ai_insights`, Edge Function `monthly-report` |
| `serverNotificationsProvider`, `notificationsProvider` | `features/notifications/data/notification_center_repository.dart` | `my_notifications()`, `mark_notifications_seen()` |

**No table:** `todayProvider`, `currentMonthProvider` (`core/providers/today_provider.dart`);
`reminderSyncProvider` and the other providers in `notification_providers.dart` (phone
notifications); `historySearchProvider`, `historyFilterProvider`; `splashImageProvider`;
`smsSourceProvider` (the phone's SMS inbox, never sent to the server). Derived from the
providers above: `monthlySpentProvider`, `homeSummaryProvider`, `recentExpensesProvider`,
`billsSummaryProvider`, `recurringRemindersProvider`, `budgetProgressProvider`,
`budgetAlertProvider`, `historyGroupsProvider`.

### Dart model → column mapping

| Dart | Column |
|---|---|
| `Expense.id` (String) | `expenses.id` (uuid as String) |
| `Expense.amountKurus` (int) | `amount_kurus` (bigint) |
| `Expense.category` (`ExpenseCategory`) | `category_id`: built-ins through `categories.key`, custom ones by id |
| `Expense.date` | `spent_at` |
| `Expense.owner` (`me` / `shared`), `Expense.groupId` | `group_id` null / not null |
| `Expense.shareKurus` | my `expense_shares.share_kurus` (null for personal expenses) |
| `Expense.paidBy`, `Expense.createdBy` | `user_id`, `created_by` (0023) |
| `Expense.source` | `source` |
| `Expense.billId`, `recurringId`, `receiptId` | `bill_id`, `recurring_id` (+ `recurring_month`), `receipt_id` |
| `Bill.type` (`BillType`) | `type` (`bill_type`, same value names) |
| `Bill.paidAt`, `Bill.paidBy` | `paid_at`, `paid_by` |
| `Bill.company`, `periodMonth`, `imagePath` | `company`, `period_month`, `image_path` (0015) |
| `RecurringExpense.dayOfMonth`, `payerId` | `day_of_month`, `payer_id` (0012) |
| `BudgetLimit.limitKurus`, `name`, `categories` | `budgets.limit_kurus`, `budgets.name`, `budget_categories` (0020) |
| `Profile.displayName`, `monthlyIncomeKurus` | `profiles.display_name`, `monthly_income_kurus` |
| `Profile.reminderSettings` | `reminder_days_before`, `reminder_every_days`, `reminder_times` (0021) |
| `Profile.notificationsSeenAt`, `Profile.language` | `notifications_seen_at` (0025), `language` (0028) |

Note: Dart `int` is 64-bit, so `bigint` kuruş fits without any conversion.

## 5. Decisions

1. **Shared needs a group.** A shared expense must belong to a group. "Ortak ev" on Gider Ekle is
   disabled until the user is in a group.
2. **Receipt with "Ben" and "Ortak" items** becomes two expenses linked by the same `receipt_id`:
   a personal one (Ben items) and a group one (Ortak items). This keeps balances and History simple.
3. **Split rule:** equal split between current members by default; leftover kuruş go to the payer.
   Since 0019 a shared item or expense can be split between chosen members ("Kişi…", Gider Ekle
   "Kişiye özel") through `add_group_expense_shares` and `receipt_items.shared_with`; the shares
   still add up to the amount.
4. **Income:** a single `monthly_income_kurus` on `profiles`. No `incomes` table for now.
5. **Bank messages:** only parsed fields are stored: bank, merchant, amount, time and kind. **No
   card digits** (`card_last4` was dropped in 0017; a merchant with 6+ digits in a row is
   refused). Duplicates are found by a plain `fingerprint` of those fields (no hash: nothing
   secret is in it). When the SMS text has no date, the key uses the **day** and leaves out the
   bank, so the inbox, the live SMS and a paste give the same key (task 37). The raw SMS text
   never leaves the device (privacy / KVKK). Details: `docs/bank-sms.md`.
6. **Receipt photos** are kept in a private Storage bucket, visible to the owner only.
7. **AI insights** are cached per month in `ai_insights`, not generated every time Report opens.
8. **Recurring expenses** are recorded when the app opens: personal ones by the app (upsert),
   shared ones by `record_group_recurring()` (0012), which the app calls. The
   `(recurring_id, recurring_month)` unique key makes duplicates impossible even if two devices
   run at the same time. A Supabase scheduled job (`pg_cron`) for months the app wasn't opened comes later.
9. **Deletes are hard deletes.** Personal rows: the owner can delete. Group expenses: the payer
   or the person who entered it (`created_by`, 0023) can delete. Group members are the exception (soft leave via `left_at`).
   In the app, expenses are deleted through `delete_expense` (0018), which keeps a receipt's
   other side; a paid bill's or a recurring item's expense isn't deleted there.
10. **Budget limits:** one limit for one or more categories (0020: `budgets` + `budget_categories`; a
    category is in at most one of a user's limits). The same limit applies every month; no history
    of past limits.
11. **Bills can be shared** through `group_id` (e.g. internet split 3 ways). Paying a group bill
    creates a group expense split equally.
12. **Receipt reading model:** Gemini 3.5 Flash-Lite on the **free tier**, called only from the
    `scan-receipt` Edge Function; the `GEMINI_API_KEY` lives only in the function's secrets.
    **Known limitation:** on the free tier Google may use the sent receipt photos to improve its
    products. Receipts can show the store, the time and sometimes the last digits of a card.
    **Mitigation for production:** switch to the paid tier, where this data use doesn't apply
    (a billing setting; no code change). The model call is in one file, so another provider
    can replace it.
13. **Money from the AI** is never a number the model calculates. It returns amounts as
    printed ("38,50"), and the Edge Function parses them to kuruş.

## 6. Requirements coverage

| Requirement (`docs/requirements.md`) | Tables |
|---|---|
| §1 AI receipt scanner, review and correct items | `receipts`, `receipt_items`, Storage `receipts`, `expenses.receipt_id` |
| §1 Manual entry (amount, category, date, note, only me / shared) | `expenses`, `categories` |
| §1 Bills with due date and paid status | `bills`, `expenses.bill_id` |
| §1 Recurring expenses (rent) | `recurring_expenses`, `expenses.recurring_id/recurring_month` |
| §2 Monthly income, Home balance | `profiles.monthly_income_kurus`, `expenses` |
| §2 Category limits, 80% / exceeded warnings | `budgets`, `budget_categories`, `monthly_category_totals` |
| §3 Bank SMS / notification reading | `bank_transactions`, `profiles.bank_reading_enabled` |
| §3 Duplicate detection and merge | `bank_transactions.status = merged` + `expense_id`, `fingerprint` |
| §4 Create group / join with invite code | `groups.invite_code`, `group_members`, `create_group`, `join_group` |
| §4 Shared expenses, who owes whom | `expenses.group_id`, `expense_shares`, `group_balances` |
| §4 Item-level split | `receipt_items.is_shared`, decision 2 |
| §4 Settle up | `settlements` |
| §4 Shared shopping list (optional) | `shopping_list_items` |
| §5 Monthly report, by category, vs last month | `monthly_category_totals` |
| §5 AI insights, savings estimate | `ai_insights` |
| Optional: bill reminders | `profiles.bill_reminders_enabled`, `reminder_days_before`, `reminder_every_days`, `reminder_times`, `bills.due_date` |
| Optional: price comparison | `receipt_items.normalized_name`, `receipts.merchant_name` |
