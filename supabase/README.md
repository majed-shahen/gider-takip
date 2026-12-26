# Supabase — Payım

Database schema for the app, written from [`docs/database.md`](../docs/database.md).
No Flutter code uses it yet.

## Run the migrations

In the Supabase dashboard: **SQL Editor → New query**. For each file, in this order,
paste the whole file and press **Run**:

| # | File | What it does |
|---|---|---|
| 1 | `migrations/0001_schema.sql` | Enums, 15 tables, constraints, indexes, `updated_at` trigger |
| 2 | `migrations/0002_auth_profiles.sql` | Creates a `profiles` row on sign-up (and for users that already exist) |
| 3 | `migrations/0003_functions_views.sql` | `is_group_member`, invite codes, group functions, `add_group_expense`, `group_member_profiles`, guard triggers, `group_balances`, `monthly_category_totals` |
| 4 | `migrations/0004_rls.sql` | Turns on Row Level Security for every table and adds all policies |
| 5 | `migrations/0005_storage.sql` | Private `receipts` bucket + owner-only file policies |
| 6 | `migrations/0006_seed.sql` | The 10 built-in categories |
| 7 | `migrations/0007_fix_rls_recursion.sql` | Fixes "infinite recursion detected in policy" on expenses: policies use security definer helpers instead of reading each other's tables |
| 8 | `migrations/0008_fix_receipts_returning.sql` | Fixes `INSERT … RETURNING` on receipts: the read policy checks `user_id` on the row before calling the helper |
| 9 | `migrations/0009_bill_payment_functions.sql` | `mark_bill_paid` / `undo_bill_paid`: bill update + its expense in one transaction (security invoker, RLS applies) |
| 10 | `migrations/0010_receipt_scanning.sql` | Receipt scanning: `receipts.discount_kurus`, the `receipt_scans` log (daily limit), `receipt_scans_today()`, `save_receipt` (receipt + items + expense in one transaction) |
| 11 | `migrations/0011_groups_app_flow.sql` | Shared house app flows: `save_receipt(…, p_group_id)` makes the "Ortak" items a group expense in the same transaction; `mark_bill_paid` / `undo_bill_paid` for group bills (undo only by the payer); `leave_group` needs a 0 balance; `group_member_profiles` also returns members who left (`left_at`); a payment with a member who left can be recorded |
| 12 | `migrations/0012_group_recurring.sql` | Shared recurring expenses (group rent): `recurring_expenses.payer_id`; only the group owner creates, edits or stops a group item; `guard_recurring_update`; `record_group_recurring()` records the month as a group expense paid by the payer (once, whoever opens the app first; skipped while the payer isn't a member) |
| 13 | `migrations/0013_item_category_budget.sql` | `monthly_category_totals`: receipt expenses count per item category; the receipt discount comes off the largest category; a group expense counts the user's share per category. Only replaces the view (safe to run again) |
| 14 | `migrations/0014_data_reset.sql` | Reset buttons in Profil: `reset_personal_data()` deletes the caller's personal data (a receipt linked to a group expense keeps its Ortak side), `reset_everything()` also leaves every group (refused while a balance isn't 0). Both return the photo paths; the app deletes those files through Storage |
| 15 | `migrations/0015_bill_scanning.sql` | Scanned utility bills: `bill_type` gets `telefon` (outside the transaction); `bills.company`, `period_month`, `image_path` with checks (no long numbers in the company, 1st of the month, photo in the creator's folder); `guard_bill_update` and `reset_personal_data` cover them |
| 16 | `migrations/0016_ai_reports.sql` | The AI monthly report on Rapor: `ai_insights.title` + length limits; `ai_report_runs` (daily limit log); `claim_ai_report_run()` (3 a day, raises `ai_report_daily_limit`) and `save_ai_report()` (only after a claim) |
| 17 | `migrations/0017_bank_sms.sql` | Bank SMS suggestions: `bank_transactions` drops `card_last4`, `message_hash` → `fingerprint`, adds `kind` (`purchase` / `online_otp`) and a check that refuses long numbers in the merchant; `save_bank_expense()` makes the expense and marks the suggestion `added` in one transaction |
| 18 | `migrations/0018_expense_delete_ai_refund.sql` | Deleting expenses: `delete_expense()` (only the payer of a group expense; not a paid bill's or a recurring item's; a receipt keeps its other side, otherwise it goes and its photo path is returned). AI reports: `ai_report_runs.refunded_at`, `refund_ai_report_run()` (a failed generation doesn't count), `claim_ai_report_run` (3 counted, 6 attempts a day) and `save_ai_report` replaced |
| 19–25 | `migrations/0019_…` to `0025_…` | Run them too, in order; each file explains itself at the top |
| 26 | `migrations/0026_security_fixes.sql` | Fixes from [`docs/security-audit.md`](../docs/security-audit.md): payments, receipt items, the scan log and a bill's paid state are written only by functions; links between rows can't be changed; group functions lock the group before checking membership; a removed member's invite code stops working. **Redeploy `scan-receipt` right after it** |
| 27 | `migrations/0027_approval_bill_id.sql` | `my_approvals()` also returns the expense's `bill_id`, so the payer can undo a group bill that waits for approval or was rejected (task 50) |
| 28 | `migrations/0028_profile_language.sql` | `profiles.language` (`tr` / `en`, null = follow the phone), task 51 |

- Each file is wrapped in `begin; … commit;`. If a file fails, **nothing** from it is saved:
  fix the problem and run the same file again.
- 0001–0004 and 0007–0012 are meant to run **once** on a fresh project (running them again fails
  with "already exists"). 0005, 0006, 0013–0018, 0026–0028 are safe to run again.
- To start over on a test project: **Database → Tables**, delete the tables, or create a new project.

## Edge Functions

### `scan-receipt`
Reads a receipt photo the app uploaded to `receipts/{user id}/{uuid}.jpg`, asks Gemini 3.5
Flash-Lite, and returns merchant, date, items and totals in kuruş (the JSON
`ScannedReceipt.fromJson` reads). It saves nothing except one `receipt_scans` log row; the app
saves the reviewed receipt with `save_receipt`.

| File | What it does |
|---|---|
| `index.ts` | Wires the real database and model into the handler |
| `handler.ts` | The flow: token, image path, photo, then the scan is counted (`claim_receipt_scan`, 0026; 429 `daily_limit`) **before** the model is asked, and finished after it. An unexpected error is 500 `server_error` |
| `db.ts` | Database and Storage calls as the user (no service-role key); every returned error is checked |
| `model.ts`, `schema.ts` | The Gemini call (40 s timeout), the JSON schema |
| `prompt.ts` | Instructions for Turkish receipts (abbreviations, lines to skip, weight lines, discounts) |
| `amounts.ts` | `parseTurkishAmount("1.234,50")` → `123450`. The model returns amounts as printed; only this code turns them into kuruş |
| `receipt.ts` | Model answer → app contract: item totals, warnings, date (Turkey time), badge, limits |
| `*_test.ts` | Unit tests: `npx deno@2.9.6 test supabase/functions/scan-receipt` |

- **No service-role key.** The function acts as the signed-in user, so RLS applies to every
  database and Storage call. `verify_jwt = false` in `config.toml` because the platform's JWT
  check doesn't work with the new publishable / JWT signing keys; the function checks the token
  itself (`auth.getUser`) and answers 401 otherwise.
- **Secrets / settings** (Dashboard → Edge Functions → Secrets):
  - `GEMINI_API_KEY` (required). Never in the app or the repo.
  - `SCAN_DAILY_LIMIT` (optional, default 30 scans per user per day, counted from midnight in
    Turkey).
- **Error answers** are `{"error": "<code>"}`: `not_signed_in` 401, `bad_request` /
  `bad_image_path` 400, `not_your_image` 403, `image_not_found` 404, `image_too_large` 413
  (over 5 MB), `daily_limit` 429, `model_failed` 502, `model_timeout` 504, `server_error` 500.

### `monthly-report`
The "AI yorumları" on Rapor (task 33). Request `POST {"month": "YYYY-MM-01"}` with the user's
token. Reads the caller's `monthly_category_totals` (this month and last month), budget limits
and income; counts a run (`claim_ai_report_run`, 3 a day); asks Gemini (the same model as
`scan-receipt`, `functions/_shared/gemini.ts`) for 2–4 short Turkish cards; saves them with
`save_ai_report` and returns them. The app shows saved cards from `ai_insights` without calling
the function again.

| File | What it does |
|---|---|
| `index.ts` | Wires the real database and model into the handler |
| `handler.ts` | The flow: token, month, empty month (422 `no_data`, not counted), the daily limit (429 `daily_limit`, before the model), one retry, save; a model failure or timeout refunds the run (`refund_ai_report_run`, 0018) |
| `db.ts` | Database calls as the user (no service-role key) |
| `report.ts` | **Numbers only** for the model: totals, changes and percents computed here; built from a whitelist, custom categories folded into "Diğer". The number check: a sentence with a number that isn't in the input is dropped |
| `model.ts`, `schema.ts`, `prompt.ts` | The Gemini call, the JSON schema, the instructions (friendly, no financial advice, only the given numbers) |
| `*_test.ts` | Unit tests (run `deno test` inside the function folder) |

- Secrets: only `GEMINI_API_KEY` (already set for `scan-receipt`).
- Errors: `not_signed_in` 401, `bad_request` / `bad_month` 400, `no_data` 422, `daily_limit`
  429, `model_failed` 502, `model_timeout` 504, `server_error` 500. `model_failed` /
  `model_timeout` don't count toward the 3 a day (after 0018).
- Deploy: `npx.cmd supabase@3.4.0 functions deploy monthly-report --use-api` (again after 0018:
  the handler calls the refund).

### Deploy (from the repo root, one command at a time)
1. `npx supabase@3.4.0 login`: opens the browser and stores a CLI access token on this machine.
2. `npx supabase@3.4.0 link --project-ref ujguklncpgjpfrpdrlit`: if it asks for the database
   password, press Enter; deploying doesn't need it.
3. `npx supabase@3.4.0 functions deploy scan-receipt --use-api`: bundles on Supabase's
   servers, so Docker isn't needed.

### Accuracy test
1. Put receipt photos (`.jpg`, `.png`, `.webp`, at most 5 MB each) in
   `supabase/tests/receipt-photos/`. The folder is gitignored: receipts are personal data.
2. Optional: `receipt-photos/expected.json`, typed from the paper receipts, so the script also
   checks against the truth: `{ "sok-1.jpg": { "total": "380,05", "items": 6 } }`.
   Utility bills go in `receipt-photos/bills/`, with an optional `bills/expected.json`:
   `{ "ck-1.jpg": { "type": "elektrik", "amount": "412,30", "due": "2026-11-28" } }`. The bills
   table shows whether each was detected as a bill, its type, amount and due date (✓/✗ against
   the truth), and a privacy check (no keys beyond the 5 allowed).
3. Set the test user's password for this PowerShell window only (it isn't shown or saved in the
   history):
   ```powershell
   $s = Read-Host 'Test password' -AsSecureString; $env:PAYIM_TEST_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
   ```
   The email is `a@test.com`; set `PAYIM_TEST_EMAIL` to use another user.
4. `node supabase/tests/scan_accuracy.mjs` (add `--verbose` to see printed → readable item names).

The script reads the URL and publishable key from `mobile/.env` (it refuses a secret key),
uploads each photo, calls the function, deletes the photo again, and prints one row per
photo plus a summary. Full answers go to `receipt-photos/results/`. Each photo counts toward
the user's daily limit.

## Check that RLS works

### Automatic check (recommended)
Paste [`tests/rls_check.sql`](tests/rls_check.sql) into the SQL Editor and run it once. It runs
the checks below as users A, B and C (their ids are at the top of the file) and shows one
table: `check_name | expected | actual | passed`, with a `TOTAL` row first. All test data is
rolled back at the end, so the database is left exactly as it was and you can run it again
any time. A failing check shows `ERROR: …` or the wrong value in `actual`; the rest still run.

### Manual checks
The SQL Editor normally runs as an admin (`postgres`) and **skips RLS**. To test as a real
user, each check below switches to the `authenticated` role and sets which user is
"signed in" (`request.jwt.claims`, the value `auth.uid()` reads).

Notes:
- Run each block as a whole (select all, Run). `set local` / `set_config(…, true)` only last
  for that run, so you are admin again afterwards.
- The editor only shows the result of the **last** statement, so every block ends with the
  query to look at.
- All test rows have names starting with `TEST`, so they are easy to delete.

### 1. Create test users
**Authentication → Users → Add user → Create new user** (tick "Auto confirm"):
`a@test.local`, `b@test.local`, `c@test.local`, `d@test.local` (any password).

### 2. Create test data (once)
A gets a personal expense and a budget limit. A creates "TEST Evi", B and C join,
then A pays a ₺100,00 shared expense. D stays outside the group.

```sql
do $$
declare
  a      uuid := (select id from auth.users where email = 'a@test.local');
  b      uuid := (select id from auth.users where email = 'b@test.local');
  c      uuid := (select id from auth.users where email = 'c@test.local');
  market uuid := (select id from public.categories where key = 'market');
  g      uuid;
  code   text;
begin
  -- Act as A for the functions that use auth.uid().
  perform set_config('request.jwt.claims', json_build_object('sub', a)::text, true);
  insert into public.expenses (user_id, title, amount_kurus, category_id)
  values (a, 'TEST A kişisel', 5000, market);
  insert into public.budget_limits (user_id, category_id, limit_kurus)
  values (a, market, 400000);
  g := public.create_group('TEST Evi');
  select invite_code into code from public.groups where id = g;

  perform set_config('request.jwt.claims', json_build_object('sub', b)::text, true);
  perform public.join_group(code);
  perform set_config('request.jwt.claims', json_build_object('sub', c)::text, true);
  perform public.join_group(code);

  perform set_config('request.jwt.claims', json_build_object('sub', a)::text, true);
  perform public.add_group_expense(g, 'TEST ortak market', 10000, market);
end $$;
```

### 3. Header used by every check
Paste this at the top of each check. It remembers the test users' ids while still admin,
then switches to the `authenticated` role.

```sql
select set_config('test.a', (select id::text from auth.users where email = 'a@test.local'), true),
       set_config('test.b', (select id::text from auth.users where email = 'b@test.local'), true),
       set_config('test.c', (select id::text from auth.users where email = 'c@test.local'), true),
       set_config('test.d', (select id::text from auth.users where email = 'd@test.local'), true);
set local role authenticated;
```

To "sign in" as a user (change `test.b` to `test.a`, `test.c` or `test.d`):

```sql
select set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'))::text, true);
```

### 4. Checklist

Admin checks (no header needed):

- [ ] **RLS is on everywhere.** Expected: 15 rows, all `true`.
  ```sql
  select tablename, rowsecurity from pg_tables where schemaname = 'public' order by 1;
  ```
- [ ] **Seed and storage.** Expected: 10 categories; bucket `receipts` with `public = false`; 4 policies.
  ```sql
  select (select count(*) from public.categories where user_id is null) as categories,
         (select public from storage.buckets where id = 'receipts') as bucket_public,
         (select count(*) from pg_policies
          where schemaname = 'storage' and policyname like 'receipts bucket:%') as storage_policies;
  ```

User checks (header + "sign in" line + query):

- [ ] **The role switch works (do this first).** As **B**. Expected: `authenticated` and B's id.
  If you see `postgres`, the editor didn't apply `set local`; the other checks would
  wrongly show everything. Use the editor's role selector ("Run as authenticated user") instead.
  ```sql
  select current_user, auth.uid();
  ```
- [ ] **A sees their own personal expense.** As **A**. Expected: `1`.
  ```sql
  select count(*) from public.expenses where title = 'TEST A kişisel';
  ```
- [ ] **B can't see A's personal expense or budget limits.** As **B**. Expected: `0 | 0`.
  ```sql
  select (select count(*) from public.expenses where title = 'TEST A kişisel') as expenses,
         (select count(*) from public.budget_limits) as limits;
  ```
- [ ] **B sees only their own profile (no one else's income).** As **B**. Expected: 1 row, B's id.
  ```sql
  select id, display_name, monthly_income_kurus from public.profiles;
  ```
- [ ] **`group_member_profiles` returns co-members' names only.** As **B**. Expected: 3 rows
  (a, b, c) with only `group_id, user_id, display_name, role`; A is `owner`.
  ```sql
  select * from public.group_member_profiles();
  ```
- [ ] **Outsiders see nothing of the group.** As **D**. Expected: `0 | 0 | 0`.
  ```sql
  select (select count(*) from public.group_member_profiles()) as members,
         (select count(*) from public.groups) as groups,
         (select count(*) from public.expenses) as expenses;
  ```
- [ ] **Equal split, leftover kuruş to the payer.** As **B**. Expected: A `3334`, B `3333`, C `3333`.
  ```sql
  select p.display_name, s.share_kurus
  from public.expense_shares s
  join public.group_member_profiles() p on p.user_id = s.user_id
  order by s.share_kurus desc;
  ```
- [ ] **Balances add up to 0.** As **B**. Expected: A `6666`, B `-3333`, C `-3333`.
  ```sql
  select p.display_name, b.paid_kurus, b.owed_kurus, b.net_kurus
  from public.group_balances b
  join public.group_member_profiles() p on p.user_id = b.user_id and p.group_id = b.group_id;
  ```
- [ ] **Monthly totals count only A's share of the group expense.** As **A**.
  Expected: one `market` row with `8334` (5000 personal + 3334 share).
  ```sql
  select c.key, t.month, t.total_kurus
  from public.monthly_category_totals t
  join public.categories c on c.id = t.category_id;
  ```
- [ ] **B can't change A's profile.** As **B**. Expected: no rows returned.
  ```sql
  update public.profiles set display_name = 'TEST hack'
  where id = current_setting('test.a')::uuid
  returning id;
  ```

These must **fail with an error** (that's the pass):

- [ ] **B can't add an expense in A's name.** As **B**. Expected: `new row violates row-level security policy`.
  ```sql
  insert into public.expenses (user_id, title, amount_kurus, category_id)
  values (current_setting('test.a')::uuid, 'TEST fake', 100,
          (select id from public.categories where key = 'market'));
  ```
- [ ] **Members can't be added directly, only through `join_group`.** As **B** (a member),
  try to add D. Expected: `new row violates row-level security policy`.
  ```sql
  insert into public.group_members (group_id, user_id)
  values ((select id from public.groups where name = 'TEST Evi'), current_setting('test.d')::uuid);
  ```
- [ ] **Wrong invite code.** As **D**. Expected: `invalid_invite_code`.
  ```sql
  select public.join_group('ZZZZZZ');
  ```
- [ ] **A group expense's amount can't be changed.** As **A**. Expected: `group_expense_amount_cannot_change`.
  ```sql
  update public.expenses set amount_kurus = 1 where title = 'TEST ortak market';
  ```
- [ ] **Only the name of a group can be changed.** As **A**. Expected: `permission denied for table groups`.
  ```sql
  update public.groups set invite_code = 'AAAAAA' where name = 'TEST Evi';
  ```

Leaving and ownership (these change the data, so run them last, in this order):

- [ ] **A member who leaves loses access.** As **C**. Expected: `0 | 0`.
  ```sql
  select public.leave_group((select id from public.groups where name = 'TEST Evi'));
  select (select count(*) from public.expenses) as expenses,
         (select count(*) from public.group_member_profiles()) as members;
  ```
- [ ] **The owner leaves → the longest-standing member becomes owner.** As **A**, then **B**.
  Expected: one row, B, `owner`.
  ```sql
  select public.leave_group((select id from public.groups where name = 'TEST Evi'));
  select set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'))::text, true);
  select display_name, role from public.group_member_profiles();
  ```
- [ ] **The last member leaves → the group is closed.** As **B**, then switch to **D** and try
  the old code. Expected: `invalid_invite_code`.
  ```sql
  select set_config('test.code', (select invite_code from public.groups where name = 'TEST Evi'), true);
  select public.leave_group((select id from public.groups where name = 'TEST Evi'));
  select set_config('request.jwt.claims', json_build_object('sub', current_setting('test.d'))::text, true);
  select public.join_group(current_setting('test.code'));
  ```
  Then, as admin (no header): `select closed_at from public.groups where name = 'TEST Evi';`
  → not null.

### 5. Clean up
As admin:
```sql
delete from public.groups where name = 'TEST Evi';
```
Then delete the 4 test users in **Authentication → Users**; their profiles, expenses and
limits are deleted with them (cascade).
