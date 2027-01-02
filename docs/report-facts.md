# Report facts — Payım (Bitirme Projesi II)

Collected from the repository on 26 December 2026 and measured again on 2 January 2027, read-only. Every number below was measured
in the repo or copied from a doc that is named next to it. "UNKNOWN" means the repo does not say.

Sources: `CLAUDE.md`, `docs/progress.md`, `docs/database.md`, `docs/security-audit.md`,
`docs/requirements.md`, `mobile/pubspec.yaml`, `mobile/pubspec.lock`, `supabase/config.toml`,
`supabase/functions/*/deno.json`, the migrations, the tests, and `git log` (72 commits, the
first on 2026-11-16, the last `f07c56a` on 2026-12-31).

> **Docs synced on 2 January 2027:** `docs/progress.md` now has rows for tasks 38–45, a real
> commit hash on every row, and no stale "Not done yet" items. `docs/database.md` describes the
> final schema after 0028. The manual run and deploy steps that are done were confirmed by the
> developer (all migrations, `rls_check.sql` 195 / 195, the `monthly-report` deploy, the email
> SMTP setup); the bilingual email templates are still open.

---

## 1. Tech stack (exact versions)

| Part | Version | Source |
|---|---|---|
| Flutter | 3.47.7 (stable, revision `abaf9c5237`, 2026-10-08) | `flutter --version` on the dev machine; `mobile/.metadata` has the same revision `abaf9c523780…` |
| Dart | 3.13.5 | `flutter --version`; pubspec `sdk: ^3.13.5`; lock `dart: ">=3.13.5 <4.0.0"`, `flutter: ">=3.47.0"` |
| flutter_riverpod / riverpod | 3.5.0 / 3.5.0 | `pubspec.lock` |
| go_router | 18.1.4 | `pubspec.lock` |
| supabase_flutter | 2.18.3 (pulls in supabase 2.16.5, gotrue 2.27.3, postgrest 2.9.1) | `pubspec.lock` |
| flutter_dotenv | 6.0.2 | `pubspec.lock` |
| google_fonts | 9.0.0 | `pubspec.lock` |
| camera / image_picker | 0.12.2 / 1.2.4 | `pubspec.lock` |
| share_plus | 13.3.1 | `pubspec.lock` |
| flutter_local_notifications / timezone | 22.0.0 / 0.11.2 | `pubspec.lock` |
| intl / shared_preferences | 0.20.3 / 2.5.6 | `pubspec.lock` |
| flutter_localizations | SDK | `pubspec.yaml` (gen-l10n, `generate: true`) |
| Dev: flutter_lints, flutter_launcher_icons, flutter_native_splash | 6.0.0, 0.14.4, 2.4.8 | `pubspec.lock` |
| AI model | `gemini-3.5-flash-lite` (Gemini 3.5 Flash-Lite, free tier) | `supabase/functions/_shared/gemini.ts` (`MODEL_ID`); database.md decision 12 |
| Gemini SDK (Deno) | `npm:@google/genai@3.6.1` | `supabase/functions/*/deno.json` |
| supabase-js (Deno) | `jsr:@supabase/supabase-js@2.119.2` | `supabase/functions/*/deno.json` |
| Supabase CLI | 3.4.0, run as `npx.cmd supabase@3.4.0 functions deploy … --use-api` | `docs/progress.md` run steps. It is not pinned in `config.toml` |
| Deployed `monthly-report` | version 4, deployed 26 December 2026 (Turkish + English) | Stated by the developer; not visible in the repo |
| Supabase Postgres version (hosted) | UNKNOWN | The security re-check ran `rls_check.sql` on a **local Postgres 17** (`docs/progress.md`, task 46) |
| Deno version | UNKNOWN. `supabase/README.md` runs the tests with `npx deno@2.9.6 test`, but on 2 January 2027 `npx deno@2.9.6 --version` failed on the dev machine ("The system cannot find the path specified"), and Deno is not installed | — |
| App version | `1.0.0+1` | `pubspec.yaml` |
| Android applicationId | `com.majedshahen.payim` | `docs/progress.md` "Before publishing" |
| Kotlin (Gradle plugin `org.jetbrains.kotlin.android`) | 2.4.0 | `mobile/android/settings.gradle.kts` |
| Android Gradle Plugin | 9.1.0 | `mobile/android/settings.gradle.kts` |
| Gradle | 9.3.1 | `mobile/android/gradle/wrapper/gradle-wrapper.properties` |
| JVM target | 17 | `mobile/android/app/build.gradle.kts` |
| Native Android code | Kotlin, 4 files, 553 lines (`MainActivity.kt`, `BankSmsReceiver.kt`, `PermissionGate.kt`, …) | `find mobile/android -name '*.kt'` |

`supabase/config.toml` holds only the project id `gider-takip` and `verify_jwt = false` for both
functions. Both functions check the user token themselves with `auth.getUser`. The database is
not managed with the CLI: the migrations are run by hand in the SQL Editor.

## 2. Project size

Line counts are raw `wc -l` (blank lines and comments included).

| Measure | Value |
|---|---|
| Dart files in `mobile/lib` | 216 |
| Lines in `mobile/lib` | 38,288, of which 8,988 are in the 3 generated l10n files (`lib/l10n/app_localizations*.dart`). Hand-written: 29,300 |
| Dart files in `mobile/test` | 84 (72 `*_test.dart` + helpers) |
| Lines in `mobile/test` | 15,693 |
| SQL migrations | 28 (`0001_schema.sql` … `0028_profile_language.sql`), 9,171 lines |
| Edge Functions | 2: `scan-receipt`, `monthly-report` (+ `_shared/gemini.ts`) |
| TypeScript in `supabase/functions` | 23 files, 3,176 lines (1,940 code + 1,236 tests) |
| `supabase/tests` | `rls_check.sql` 3,281 lines, `scan_accuracy.mjs` 355, `wipe_all_data.sql` 96 |
| Screens (`*_screen.dart`) | 24: onboarding, login, register, verify_email, forgot_password, splash, home, add_expense (also edit), history, bills, budget, categories, groups, group_detail, ledger, bank_alert, notifications, profile, report, scan, scan_review, scan_result, bill_result, receipt_detail |
| go_router routes (`path:` entries) | 23 (`core/router/app_router.dart`) |
| Shared widgets (`core/widgets/`) | 27 files |
| Localized strings | 665 keys in `app_tr.arb`, 665 in `app_en.arb` |
| Database tables | 19 now. 20 were created; `budget_limits` was dropped in 0020 |
| Commits | 72 |

## 3. Folder structure and architecture

```
gider-takip/
├─ CLAUDE.md
├─ docs/                 requirements, design/ (design-system + screen mockups), database.md,
│                        security-audit.md, progress.md, bank-sms.md, email-auth-setup.md, review.md
├─ mobile/               Flutter app (Android first)
│  ├─ android/           Gradle + Kotlin (SMS receiver, permission channels)
│  ├─ lib/
│  │  ├─ main.dart
│  │  ├─ l10n/           app_tr.arb (source), app_en.arb, generated AppLocalizations
│  │  ├─ core/           config, data, errors, l10n, models, providers, router, theme, utils, widgets
│  │  └─ features/       auth, bank, bills, budget, categories, expenses, groups, home,
│  │                     notifications, profile, report, scan, splash
│  │       └─ <feature>/ presentation/ · data/ · providers/  (bank/ also has background/)
│  └─ test/              72 test files + helpers (fake backend, pumpApp)
├─ supabase/
│  ├─ migrations/        0001–0028 (.sql)
│  ├─ functions/         scan-receipt/, monthly-report/, _shared/
│  └─ tests/             rls_check.sql, scan_accuracy.mjs, wipe_all_data.sql
└─ web/                  (postponed, not created)
```

**Layers.** There is **no `domain/` folder**. Every feature has three layers:
- **presentation/**: screens and widgets. They read state with `ref.watch` and use only the
  theme (`core/theme`) and shared widgets (`core/widgets`).
- **providers/**: Riverpod `Notifier` / `AsyncNotifier` classes. They hold the state, call the
  repositories, and rebuild when the session (`userSessionProvider`), the day
  (`todayProvider`) or the language (`appLanguageProvider`) changes.
- **data/**: models, repositories and pure logic.
  - Each repository is an abstract class with a Supabase implementation and an in-memory fake
    for tests.
  - The pure functions have unit tests (`receipt_math.dart`, `budget_progress.dart`,
    `reminder_planner.dart`, `sms_parser.dart`, `equal_split.dart`…).

Models shared across features live in `core/models/` (`Expense`, `ExpenseCategory`, `BillType`,
`receiptCategoryParts`). Together with the pure functions in `data/`, they play the role of a
domain layer.

**Server.**
- The rules that protect money live in PostgreSQL: RLS policies, security-definer functions
  and guard triggers.
- The two Edge Functions (Deno) are the only code that talks to Gemini. Each is split into
  `handler.ts` (the flow, with injected dependencies), `db.ts`, `model.ts`, `prompt.ts`,
  `schema.ts` and the pure logic files.

## 4. Database

### Tables (19)

| Table | Purpose (one line) |
|---|---|
| `profiles` | One row per user (created by the `handle_new_user` sign-up trigger): name, monthly income, switches, reminder settings, `language`, `notifications_seen_at` |
| `categories` | 10 built-in categories (`user_id` null, `key` = Dart enum name) plus each user's custom ones |
| `expenses` | The central table. Personal (`group_id` null) and group expenses, with `source` manual/receipt/bank and links to receipt, bill and recurring item. Approval state since 0024 |
| `expense_shares` | For group expenses: what each member owes (`share_kurus`). Approval state since 0024 |
| `receipts` | Scanned receipt header: merchant, date, printed total, discount, photo path, `shared_label` |
| `receipt_items` | Line items of a receipt: name, normalized name, quantity, kuruş, category, `is_shared`, `shared_with` (0019) |
| `receipt_scans` | Log of every scan attempt (status, time, tokens). Used for the daily limit of 30 |
| `bills` | Utility bills (personal or group): type, amount, due date, paid state, company/period/photo for scanned bills |
| `recurring_expenses` | Monthly items such as rent; group items have a `payer_id` |
| `budgets` | A monthly limit (0020), for one or more categories |
| `budget_categories` | Which categories a budget covers (a category is in at most one of a user's budgets) |
| `groups` | Shared house: name, 6-character invite code, `closed_at` |
| `group_members` | Membership with role owner/member. A soft leave sets `left_at` |
| `settlements` | "Paid back" records. Since 0022 linked to a ledger line; written only by `set_line_paid` |
| `ledger_entries` | Manual Hesap defteri lines between two members (0022), with approval |
| `bank_transactions` | Parsed bank SMS candidates (never the raw text): bank, merchant, amount, time, `fingerprint`, status |
| `shopping_list_items` | Optional group shopping list. The table exists; the app does not use it (progress.md) |
| `ai_insights` | Saved AI report cards per user and month |
| `ai_report_runs` | One row per AI report generation: daily limit, `refunded_at`, `saved_at` |

Dropped: `budget_limits` (0001, replaced by `budgets` + `budget_categories` in 0020).
Storage: one **private** bucket `receipts`, path `{user_id}/{uuid}.ext`, 5 MB, JPEG/PNG/WebP.

Views:
- `group_balances` (`security_invoker`): net balance per member and group.
- `monthly_category_totals` (`security_invoker`): my totals per month and category. It counts
  only my share of group expenses and splits a receipt by its items' categories.

### Main relations (for the ER diagram)
- `profiles` 1–N `expenses` (payer, `user_id`; plus `created_by` since 0023)
- `expenses` 1–N `expense_shares` (on delete cascade). `profiles` 1–N `expense_shares`
- `groups` 1–N `group_members` N–1 `profiles`
- `groups` 1–N `expenses`, `bills`, `recurring_expenses`, `settlements`, `ledger_entries`,
  `shopping_list_items`
- `receipts` 1–N `receipt_items`. `receipts` 1–N `expenses` (one receipt → a personal and/or
  a group expense)
- `bills` 1–0..1 `expenses` (unique `bill_id`; `on delete set null` since 0026)
- `recurring_expenses` 1–N `expenses` (unique `(recurring_id, recurring_month)`)
- `categories` 1–N `expenses`, `receipt_items`, `recurring_expenses`, `budget_categories`
- `budgets` 1–N `budget_categories`
- `bank_transactions` N–0..1 `expenses`
- `settlements` → `expenses` (`expense_id` + `line_part`) or → `ledger_entries`
- `profiles` 1–N `receipts`, `bills`, `budgets`, `bank_transactions`, `ai_insights`,
  `ai_report_runs`, `receipt_scans`, custom `categories`

### How RLS works
- **RLS is on for every table.** All policies are `to authenticated`; `anon` has no table
  access (security-audit.md, "Checked and OK").
  - The migrations contain 81 `create policy` and 38 `drop policy` statements.
  - The number of policies live now: UNKNOWN (not measured on the database).
- **Rule shape:**
  - personal rows: owner only (`user_id = auth.uid()`);
  - group rows: current members only (`is_group_member(group_id)`, `left_at is null`);
  - `profiles`: owner only. Co-members' names come from `group_member_profiles()`, so
    `monthly_income_kurus` never leaks.
- **No policy loops (0007).** A policy may read another table directly only if that table's
  policies read nothing else. Otherwise it calls a security-definer helper (`is_group_member`,
  `can_read_expense`, `owns_receipt`, `can_read_receipt`, …). 0007 fixed an "infinite
  recursion detected in policy" between `expenses` and `receipts`.
- **Own columns first (0008).** `INSERT … RETURNING` checks the SELECT policy on the new row,
  so read policies check `user_id = auth.uid()` before calling a helper.
- **Money is written only through functions.**
  - `add_group_expense`, `save_receipt`, `mark_bill_paid` / `undo_bill_paid`, `delete_expense`,
    `save_bank_expense`, `set_line_paid`, `save_ledger_entry`, `record_group_recurring`,
    `claim_receipt_scan` / `finish_receipt_scan`, `claim_ai_report_run` / `refund_ai_report_run`
    / `save_ai_report`, `reset_personal_data` / `reset_everything`, `create_group` / `join_group`
    / `leave_group` / `remove_member`.
  - Since 0026, `settlements`, `receipt_items` and `receipt_scans` have no direct write
    policies.
- **SECURITY DEFINER hygiene** (security-audit.md):
  - every definer function sets `search_path = ''`, uses schema-qualified names, checks
    `auth.uid()` first, and has `EXECUTE` revoked from `public, anon`;
  - internal helpers and triggers are also revoked from `authenticated`;
  - `create_group_expense` (0026) can't be called by any client role.
  - Measured: 54 distinct `public.*` function names are created across the migrations, and
    the text `security definer` appears 70 times. The exact number of definer functions now:
    UNKNOWN.
- **Guard triggers.** These cover column rules that RLS can't express:
  - `guard_expense_update`: owner, group, the receipt/bill/recurring links and a group amount
    never change; approval columns are not writable;
  - `guard_bill_update`: the paid state changes only through the functions; the amount is
    fixed while a bill is paid;
  - `guard_recurring_update` and `guard_shopping_item_update`.
- **Locks.**
  - Advisory locks, `pg_advisory_xact_lock(hashtext(...))`:
    - `'ai_report_runs:' || uid`, used in 5 places: claim, refund and save of AI reports;
    - `'receipt_scans:' || uid`, used once, in `claim_receipt_scan`, the daily scan limit.

    Two parallel calls can't both pass a limit.
  - Row locks: since 0026 every function that changes a group balance locks the `groups` row
    (`for update`) **before** checking membership (SEC-15).
  - `record_group_recurring` locks the group and uses `on conflict do nothing`, so rent is
    recorded once per month.
- **Test.**
  - `supabase/tests/rls_check.sql` runs as test users A, B and C. It impersonates each with
    `request.jwt.claims` + `set local role authenticated`.
  - It tries the allowed and the forbidden actions, collects the results, and rolls everything
    back.

## 5. Key features

### 5.1 Money as integer kuruş
- Every amount is an `int` in kuruş in Dart and a `bigint` in SQL, with `check (> 0)` or
  `check (>= 0)`. ₺183,40 = 18340.
- Splits and percentages use integer division. Leftover kuruş go to a named party: the payer,
  or the larger side.
- Text becomes money only in `parseKurus` (digits only, for typing) and in `parseTurkishAmount`
  (printed receipts, bills and SMS).
- Display goes through `formatKurus`, which follows the language: `₺1.234,56` / `₺1,234.56`.
- Files: `mobile/lib/core/utils/money_format.dart`, `core/utils/amount_entry.dart`,
  `supabase/functions/scan-receipt/amounts.ts`.

```dart
// mobile/lib/core/utils/money_format.dart
String formatKurus(int kurus, {bool showDecimals = true, AppLanguage? language}) {
  final english = (language ?? appLanguage) == AppLanguage.en;
  final thousands = english ? ',' : '.';
  final decimal = english ? '.' : ',';
  final abs = kurus.abs();
  final whole = (abs ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(thousands);
    grouped.write(whole[i]);
  }
  final fraction = showDecimals
      ? '$decimal${(abs % 100).toString().padLeft(2, '0')}' : '';
  return '${kurus < 0 ? '-' : ''}₺$grouped$fraction';
}
```

### 5.2 Email OTP sign-up and password reset (task 48)
- Sign-up calls `auth.signUp` with `display_name` metadata. The 0002 trigger creates the
  `profiles` row.
- With "Confirm email" on there is no session yet, so the app opens **E-postanı doğrula**. The
  user types the 6-digit code from the email (`verifyOTP`, type `signup`).
- "Kodu tekrar gönder" has a 60-second countdown.
- **Şifremi unuttum:** `resetPasswordForEmail` → code (`verifyOTP`, type `recovery`) → new
  password (`updateUser`). The recovery code already signs the user in, so `AuthNotifier`
  holds auth events until the new password is saved.
- A sign-up with an address already in use comes back from Supabase as a user with no
  identities. The app reports it as "email in use".
- Settings and bilingual templates (OTP length 6, expiry 900 s, custom SMTP):
  `docs/email-auth-setup.md`.
- Files: `features/auth/data/supabase_auth_repository.dart`,
  `features/auth/presentation/verify_email_screen.dart`, `forgot_password_screen.dart`.

```dart
// features/auth/data/supabase_auth_repository.dart
final response = await _auth.signUp(
  email: email, password: password, data: {'display_name': name});
final user = response.user;
// With "Confirm email" on, Supabase doesn't reveal that an email is
// taken: it answers with a fake user that has no identities.
if (user != null && (user.identities?.isEmpty ?? false)) {
  throw const AuthFailure(AuthFailureKind.emailInUse);
}
if (response.session == null) return const SignUpResult(null); // → verify screen
...
final response = await _auth.verifyOTP(
    email: email, token: code, type: OtpType.signup);
```

### 5.3 Receipt scan with Gemini
**Flow.**
1. The app uploads the photo to the private bucket (`{uid}/{uuid}.jpg`; jpg/png/webp, at most
   5 MB) and calls `scan-receipt`.
2. The function checks:
   - the token (`getUser`);
   - the path pattern and that the folder is the caller's own;
   - the size.
3. It **claims a scan before calling the model** (`claim_receipt_scan`, daily limit 30, under
   an advisory lock).
4. It sends the image to Gemini 3.5 Flash-Lite with a JSON schema.
5. It turns the answer into the app's contract and records the result (`finish_receipt_scan`).
6. The app shows **Tarama Sonucu** for review. Nothing is saved until the user taps Kaydet.
   Then `save_receipt` saves the receipt, its items, and the personal and/or group expense in
   one transaction. The receipt id is made once per scan, so a retry never saves twice.

**Prompt idea** (`scan-receipt/prompt.ts`, 122 lines):
- the model only **reads**. Every amount comes back as the printed text ("38,50"), so the model
  never does arithmetic;
- it decides the document type first: receipt / bill / unknown;
- it skips tax, total and payment lines;
- it expands abbreviations to readable Turkish and keeps the raw text;
- weight lines belong to the next product;
- it knows the "Ürün İndirimleri" block;
- it warns about look-alike digits;
- it never writes ID numbers, names or addresses (KVKK).

**Year correction** (`receipt.ts`, `correctReceiptYear`, task 43, commit `e70882d`):
- the model sometimes read a recent receipt as last year;
- a date in the previous year whose day and month this year is not in the future and at most
  60 days ago is moved to this year, with the warning `year_corrected`;
- the model also gets today's date;
- `readDate` refuses years before 2000 and dates more than a day in the future.

**Validation.**
- Amounts are parsed by `parseTurkishAmount` (at most ₺10.000.000).
- The answer is checked against the schema (`schema.ts`); anything outside the contract is
  rejected.
- Warnings: `price_missing`, `quantity_mismatch`, `date_missing`, `total_missing`,
  `year_corrected`.
- The app checks sum(items) − discount against the printed total (`checkReceipt`) and shows a
  mismatch banner. This only warns, so a correct scan saves with one tap.
- An amount over ₺20.000 asks "Tutarı kontrol et".

**Main files:** `supabase/functions/scan-receipt/{handler,receipt,prompt,amounts,schema,model,db}.ts`,
`mobile/lib/features/scan/{data,providers,presentation}/`, migrations 0010, 0011, 0019, 0023, 0026.

```ts
// supabase/functions/scan-receipt/receipt.ts
export function correctReceiptYear(purchasedAt: string, now: Date): string | null {
  const m = purchasedAt.match(/^(\d{4})-(\d{2})-(\d{2})(T.*)$/);
  if (!m) return null;
  const [year, month, day] = [Number(m[1]), Number(m[2]), Number(m[3])];
  const local = new Date(now.getTime() + 3 * 60 * 60 * 1000);   // Turkey time
  const thisYear = local.getUTCFullYear();
  if (year !== thisYear - 1) return null;
  const today = Date.UTC(thisYear, local.getUTCMonth(), local.getUTCDate());
  const candidate = Date.UTC(thisYear, month - 1, day);
  if (new Date(candidate).getUTCDate() !== day) return null;   // 29.02
  const daysAgo = (today - candidate) / DAY_MS;
  if (daysAgo < 0 || daysAgo > YEAR_FIX_DAYS) return null;     // 60 days
  return `${thisYear}-${m[2]}-${m[3]}${m[4]}`;
}
```

### 5.4 Bill scan (task 32)
- The same camera and the same function read utility bills. The model returns
  `document_type: "bill"` with type, company, amount, due date and period.
- The function then:
  - parses the amount with the same `parseTurkishAmount`;
  - parses the due date (`parseDueDate` refuses a year more than one year ahead);
  - parses the period (`parsePeriod`: "Kasım 2026", "11/2026", or a reading range → the month
    of the last date);
  - cleans the company name (`cleanCompany`: digit runs of 5+ are removed, at most 60
    characters).
- The app shows **Faturayı kontrol et** and saves an **unpaid bill**.
  - It warns about duplicates: same type, company, period and amount.
  - "Fatura mı?" / "Fiş mi?" switches between the two reviews without a new scan.
- **Privacy:** there is no field for a subscriber number, address or name, and the database
  refuses a company with 6+ digits in a row.
- Files: `scan-receipt/bill.ts`, `features/scan/presentation/bill_result_screen.dart`,
  migration 0015.

```ts
// supabase/functions/scan-receipt/bill.ts
export function cleanCompany(text: unknown): string | null {
  const cleaned = cleanName(typeof text === "string" ? text.replace(/\d{5,}/g, " ") : "")
    .replace(/[\s\-:/#.,]+$/u, "")
    .trim();
  const short = [...cleaned].slice(0, MAX_COMPANY_LENGTH).join("").trim();
  return short || null;
}

export function parseDueDate(text: string, now: Date): string | null {
  const found = readDate((text ?? "").trim());
  if (found === null) return null;
  if (found.year > now.getUTCFullYear() + 1) return null;   // a misread "2062"
  return `${found.year}-${pad(found.month)}-${pad(found.day)}`;
}
```

### 5.5 Bank SMS parsing, including the background case (tasks 34–35)
- SMS are parsed **only on the phone**, with rules (`sms_parser.dart`). No SMS text goes to
  Gemini or the server.
- Only bank, merchant, amount, time and kind are kept. Card masks and 4+ digit runs are
  stripped from the merchant, and the database refuses 6+ digits.
- The Ziraat online-payment format is **verified** with real messages. The general purchase
  rules for other banks are **unverified**.
- Ignored: havale/EFT/FAST, incoming money, balance, campaign and login-code messages.
- Nothing is saved automatically. **Banka harcamaları** lists candidates with Kaydet / Yoksay.
  - Same amount on the same day as an existing expense → "zaten kayıtlı olabilir" (merge or add
    separately).
  - A `fingerprint`, unique per user, stops the same SMS twice.
- **Background:** `BankSmsReceiver.kt` (manifest receiver, `BROADCAST_SMS`) starts a headless
  Flutter engine. It runs the **same Dart `parseBankSms`**; Kotlin never parses.
  - A purchase shows a notification with merchant + amount only.
  - Nothing is sent to the server.
  - Since 51c the isolate sets the language from SharedPreferences first.
- Files: `features/bank/data/sms_parser.dart`, `features/bank/background/bank_sms_background.dart`,
  `android/.../BankSmsReceiver.kt`, `MainActivity.kt`, migration 0017, `docs/bank-sms.md`.

```dart
// features/bank/background/bank_sms_background.dart
Future<bool> handleBackgroundSms(List<String> args, LocalNotifications notifications) async {
  if (args.isEmpty) return false;
  final millis = args.length > 2 ? int.tryParse(args[2]) : null;
  final parsed = parseBankSms(
    args[0],
    sender: args.length > 1 && args[1].isNotEmpty ? args[1] : null,
    receivedAt: millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis),
  );
  if (parsed is! BankPurchase) return false;          // havale, balance, code… → nothing
  final text = bankNotificationText(parsed);           // merchant + amount only
  await notifications.showBank(
    id: notificationId('bank:${parsed.fingerprint}'),  // same SMS twice → replaced
    title: text.title, body: text.body);
  return true;
}
```

### 5.6 Budget and limits (tasks 7, 15, 30, 39)
- A **budget** is one monthly amount for one or more categories (0020: `budgets` +
  `budget_categories`; a category is in at most one budget).
- Spending is my part of each expense for this month, per category (`Expense.categoryParts`):
  - a receipt counts by its items' categories;
  - the receipt discount comes off the largest category;
  - a group expense counts only my share.

  SQL uses the same rule (`monthly_category_totals`, 0013).
- Levels: ok, **warning from 80 %**, exceeded. The level uses integer math.
- After a save, Home shows a SnackBar when a limit reaches 80 % or goes over.
- Custom categories (task 39) are written through `save_category` / `delete_category`.
- Files: `features/budget/data/budget_progress.dart`, `core/models/receipt_category_parts.dart`,
  migrations 0013, 0020.

```dart
// features/budget/data/budget_progress.dart
const warningPercent = 80;

/// Integer math only: no doubles for money comparisons.
BudgetLevel get level {
  if (spentKurus > limitKurus) return BudgetLevel.exceeded;
  if (spentKurus * 100 >= limitKurus * warningPercent) return BudgetLevel.warning;
  return BudgetLevel.ok;
}

/// Whole percent, rounded down: 1290 of 1500 → 86.
int get percent => spentKurus * 100 ~/ limitKurus;
```

### 5.7 Bills and reminders (tasks 6, 13, 27, 29, 35, 40)
- Bills have a status: Ödendi / X gün kaldı / Gecikti.
- "Ödendi" calls `mark_bill_paid`: the bill and its expense change in one transaction.
  - A group bill becomes a group expense split equally.
  - "Geri al" (`undo_bill_paid`) is for the payer only.
- Recurring items (rent):
  - a personal item adds this month's expense once, with upsert on
    `(recurring_id, recurring_month)`;
  - a shared item is recorded by `record_group_recurring`, paid by the chosen payer.
- **Reminders** are planned on the phone by the pure `planReminders`:
  - from N days before the due day, every M days, at 1–3 chosen times (0021);
  - the due day always gets one;
  - rent gets one the day before, for its payer only;
  - at most 60 alarms.
- `reminderSyncProvider` plans them again whenever bills, recurring items, groups, the switch
  or the language change.
- Scheduling: `zonedSchedule` in `Europe/Istanbul` with `inexactAllowWhileIdle`, so no
  exact-alarm permission is needed.
- Files: `features/bills/`, `features/notifications/data/reminder_planner.dart`,
  `local_notifications.dart`, migrations 0009, 0012, 0021.

```dart
// features/notifications/data/reminder_planner.dart (inside planReminders)
for (final bill in bills) {
  if (bill.isPaid) continue;                       // paid → no reminders
  String? groupName;
  if (bill.isGroupBill) {
    final group = groupById(groups, bill.groupId);
    if (group == null || !group.isCurrentMember(myId)) continue;
    groupName = group.group.name;
  }
  final due = DateTime(bill.dueDate.year, bill.dueDate.month, bill.dueDate.day);
  for (final day in settings.billDays(due)) {
    final daysLeft = DateTime.utc(due.year, due.month, due.day)
        .difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    for (final t in times) {
      add('bill:${bill.id}:${_dateKey(day)}:${formatReminderTime(t)}',
          DateTime(day.year, day.month, day.day, t ~/ 60, t % 60),
          billReminderTitle,
          billReminderText(bill, daysLeft: daysLeft, groupName: groupName));
    }
  }
}
```

### 5.8 Ortak Ev: groups, invites, ledger (Hesap defteri), approvals, balances (tasks 22–29, 38, 42, 44, 50)
**Groups and invites.**
- `create_group` makes the group and makes the caller its owner.
- The invite code has 6 characters from cryptographic random bytes, without 0/O/1/I.
- `join_group(code)` adds the caller. A closed group can't be joined.
- `leave_group` is refused while the balance isn't ₺0. Ownership moves to the longest-standing
  member, and the last member leaving closes the group.
- `remove_member` changes the invite code (0026).

**Expenses and splits.**
- `add_group_expense` splits equally among current members; leftover kuruş go to the payer
  (10000 / 3 → 3334 / 3333 / 3333).
- Custom splits between chosen members came in 0019 (`add_group_expense_shares`, "Kişi…").
- A receipt's "Ortak" items become a group expense in the same transaction as the receipt.
- "Kim ödedi?" (0023) lets another member be the payer.

**Hesap defteri (0022).**
- `group_ledger` lists every line between me and one other member: expenses, receipt parts and
  manual `ledger_entries`.
- Only the creditor can tick a line ✓ (`set_line_paid`), which writes the linked settlement.
- `my_pair_balances` gives the balance per member. Their sum equals my `group_balances` net.

**Approvals (0024–0025).**
- An entry someone else creates about me counts only after I approve it:
  - pending shares are not in the balances;
  - Reddet takes a reason;
  - the creator can "Tekrar gönder".
- Since 0026, a group bill paid by the person who added it also waits for approval.
- Since 0027, the payer can undo such a payment while it is pending or rejected.
- Shared rent counts without approval (an accepted risk; see SEC-02).

**Balances.** `group_balances`:
`net = paid − owed + settlements sent − settlements received + ledger lent − ledger borrowed`.
The sum over a group is always 0.

**Files:** `features/groups/{data,providers,presentation}/` (`groups_repository.dart`,
`ledger.dart`, `approval.dart`, `equal_split.dart`, `ledger_screen.dart`, `group_detail_screen.dart`),
migrations 0003, 0011, 0012, 0019, 0022–0027.

```sql
-- supabase/migrations/0026_security_fixes.sql — which shares must be approved
create or replace function public.share_approval_on_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_e public.expenses%rowtype;
begin
  select * into v_e from public.expenses e where e.id = new.expense_id;
  if v_e.group_id is not null and v_e.recurring_id is null
     and (v_e.bill_id is null
          or exists (select 1 from public.bills b
                     where b.id = v_e.bill_id and b.user_id = v_e.user_id))
     and new.share_kurus > 0
     and new.user_id <> v_e.user_id
     and new.user_id is distinct from v_e.created_by then
    new.approval := 'pending';  new.approval_at := now();
  else
    new.approval := 'approved'; new.approval_at := null;
  end if;
  new.reject_reason := null;
  return new;
end; $$;
```

### 5.9 AI monthly report (tasks 33, 37, 51c)
- Rapor computes the monthly charts on the phone: a donut, 6-month bars and categories with
  their change from last month. "AI raporu oluştur" calls the `monthly-report` function.
- **Privacy:**
  - the model gets **only numbers** computed on the server: totals, changes, percentages,
    limits, income and a month-end forecast;
  - category names come from a fixed list;
  - no merchant, item, group, person, note or custom category name is sent.
- **Number validation:** `allowedNumbers` collects every number in the input. `cleanInsights`
  drops any sentence (or title) that has a number not in that set. With fewer than 2 cards
  left, the function asks the model once more (`askWithOneRetry`).
- **Daily limit:** 3 counted reports per user per day (Turkey time) and 6 attempts in total.
  `claim_ai_report_run` counts the run under an advisory lock **before** the model is called.
- **Refund:** a model failure or timeout, or an answer with no card left, refunds the run
  (`refund_ai_report_run`). A saved run (`saved_at`, 0026) can never be refunded.
- Cards are cached in `ai_insights` and shown again without a new call.
- Since 51c the request carries `language`; English uses an English prompt and English number
  parsing.
- Files: `supabase/functions/monthly-report/{handler,report,prompt,model,db}.ts`,
  `mobile/lib/features/report/`, migrations 0016, 0018, 0026.

```ts
// supabase/functions/monthly-report/report.ts
export function numbersIn(text: string, language: Language = "tr"): string[] {
  return (text.match(/\d+(?:[.,]\d+)*/g) ?? []).map((token) => {
    let t = token;
    if (language === "en") {
      if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(t)) t = t.replaceAll(",", "");
    } else {
      if (/^\d{1,3}(\.\d{3})+(,\d+)?$/.test(t)) t = t.replaceAll(".", "");
      t = t.replace(",", ".");
    }
    const n = Number(t);
    return Number.isFinite(n) ? String(n) : token;
  });
}
function hasOnly(text: string, allowed: Set<string>, language: Language): boolean {
  return numbersIn(text, language).every((n) => allowed.has(n));   // else the sentence is dropped
}
```

### 5.10 Notifications (tasks 35, 40, 44b, 45)
- **Local phone notifications only, no server push.** `flutter_local_notifications` 22.0.0 has
  three Android channels:
  - reminders;
  - bank SMS;
  - approvals ("Onay bekleyen N kayıt var", shown when the app starts or resumes).
- All of them use `NotificationVisibility.private`, so lock-screen privacy is respected
  (SEC-12).
- Android 13+ asks for `POST_NOTIFICATIONS` after an explanation dialog.
- Background reliability (task 40):
  - the app asks to ignore battery optimizations;
  - on Xiaomi, Samsung, Huawei, Oppo, Vivo and OnePlus it opens the maker's autostart screen;
  - the plugin's boot receiver restores the alarms after a reboot.
- **Notification center (task 45, 0025):** a bell on Home and the Bildirimler page, built from
  existing data by `my_notifications()`, with `profiles.notifications_seen_at` for the unread
  badge.
- Files: `features/notifications/{data,providers,presentation}/`, `PermissionGate.kt`, migration 0025.

```dart
// features/notifications/data/local_notifications.dart (syncReminders)
await _cancelReminders();
final zone = turkeyZone();                       // Europe/Istanbul
for (final r in plan) {
  await _plugin.zonedSchedule(
    id: r.id,
    scheduledDate: tz.TZDateTime(zone, r.at.year, r.at.month, r.at.day,
        r.at.hour, r.at.minute),
    notificationDetails: _reminders,              // visibility: private
    // Inexact: no exact-alarm permission needed.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    title: r.title, body: r.body, payload: remindersPayload,
  );
}
```

### 5.11 English / Turkish localization (task 51: `dc0bbe0`, `87a98ef`, `4e2b2cd`)
- Flutter gen-l10n: `app_tr.arb` is the source, `app_en.arb` the translation, 665 keys each.
  English counts use ICU plurals.
- `context.l10n` is used in widgets. `currentL10n` is used in code without a context: error
  mappers, notifications, the background isolate.
- Choice order: the profile's `language` (0028) → the value saved on the phone
  (SharedPreferences, read before the first frame) → English on an English phone → Turkish.
- **Profil › Dil** switches at once.
- Money and dates follow the language.
- **Rule:** amounts printed on receipts, bills and bank SMS are **always parsed in the Turkish
  format**, whatever the UI language. A test checks this.
- Not translated: names typed by the user or read from paper.
- Email templates are bilingual (`docs/email-auth-setup.md`).
- Files: `mobile/l10n.yaml`, `lib/l10n/`, `core/l10n/{app_language,l10n,language_store}.dart`,
  `features/profile/providers/language_provider.dart`.

```dart
// mobile/lib/core/l10n/app_language.dart
enum AppLanguage {
  tr, en;
  Locale get locale => Locale(name);
  String get code => name;
  static AppLanguage? fromCode(String? code) => values.asNameMap()[code];
}

AppLanguage languageForPhone(Locale phoneLocale) =>
    phoneLocale.languageCode == 'en' ? AppLanguage.en : AppLanguage.tr;

/// The profile's (chosen maybe on another phone), else the one saved on
/// this phone, else the phone's own language.
AppLanguage resolveLanguage({AppLanguage? profile, AppLanguage? saved,
    required AppLanguage phone}) => profile ?? saved ?? phone;
```

### 5.12 State restoration (task 49)
- **Cause, checked on a Redmi (MIUI) with `dumpsys activity exit-info`:** MIUI killed the app in
  the background (`reason=OTHER KILLS BY SYSTEM description=camera boost`), and the app came
  back on the splash.
- **Fix:** Flutter state restoration, with no new package.
  - `restorationScopeId` on `MaterialApp.router` (`'app'`), on `GoRouter` (`'router'`), on the
    tab shell and on its 4 branches; `restorationId` on every page.
  - Gider Ekle keeps its whole draft as one restorable JSON string.
  - An open receipt or bill review comes back as scanned (`PendingScan` → `ScanController.restore`
    downloads the photo again).
- Checked on the phone with `adb shell am kill` (progress.md, task 49).
- Files: `core/router/app_router.dart`, `main.dart`, `features/expenses/presentation/add_expense_screen.dart`,
  `features/scan/presentation/scan_screen.dart`.

```dart
// features/expenses/presentation/add_expense_screen.dart
final _draft = RestorableStringN(null);

@override
String get restorationId => 'add-expense';

@override
void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
  registerForRestoration(_draft, 'draft');
  final saved = _draft.value;
  if (saved != null) _applyDraft(jsonDecode(saved) as Map<String, dynamic>);
  _noteController.addListener(_saveDraft);
}

@override
void setState(VoidCallback fn) {
  super.setState(fn);
  _saveDraft();               // every form change is saved
}
```

## 6. Security audit (`docs/security-audit.md`, 16 December 2026)

This was a read-only static audit of migrations 0001–0025, the Edge Functions, Storage,
`mobile/lib`, `mobile/android` and the lock files.

| Severity | Count |
|---|---:|
| Kritik (critical) | 2 |
| Yüksek (high) | 4 |
| Orta (medium) | 9 |
| Düşük (low) | 7 |
| **Total** | **22** |

**Final status** (from the audit doc's status table; commits `0098375` DB + functions,
`1c91a9a` app side, `d3cc257` re-check):

| Status | Count | Findings |
|---|---:|---|
| Fixed | 15 | SEC-01, 02, 03, 04, 05, 07, 08, 09, 11, 12, 13, 14, 15, 16, 17 |
| Partly fixed | 4 | SEC-18, 19, 20, 21 |
| Deferred | 3 | SEC-06, 10, 22 |
| False positive | 0 | — |

"12 fixed, 2 partly, 8 deferred" was the state after the database step only. The app-side fixes
(SEC-11, 12, 16, 18, 19) came in the next commit, `1c91a9a`. The audit doc's table is the final
status; the task-46 row of `docs/progress.md` now gives both.

**What was fixed (main points):**
- **SEC-01 (Kritik):** a debtor could insert a settlement and erase their own debt. The direct
  insert on `settlements` is gone; only the creditor records a payment, via `set_line_paid`.
- **SEC-02 (Kritik):** `add_group_expense` with a `p_bill_id` skipped approval.
  - It now refuses bill and recurring ids, and the internal `create_group_expense` is private.
  - A self-paid group bill now needs approval.
  - Remaining risk (accepted): shared rent counts without approval. Only the owner can create it.
- **SEC-03:** changing an expense's `receipt_id` opened another user's receipt. The links are
  now frozen by `guard_expense_update`.
- **SEC-04:** deleting a bill cascaded to the payer's expense. A paid bill can't be deleted, and
  the link is `on delete set null`.
- **SEC-05:** a race let parallel scans pass the daily limit. `claim_receipt_scan` now counts
  under an advisory lock before Gemini is called, and every DB error is checked.
- **Medium findings:**
  - SEC-07: no direct `receipt_items` writes;
  - SEC-08: the bill paid state changes only through the functions;
  - SEC-09: AI limit bypass fixed with `saved_at`;
  - SEC-11: `allowBackup="false"`;
  - SEC-12: private notification visibility;
  - SEC-13: the invite code rotates on remove, and a group can't be deleted;
  - SEC-14: shopping item guard;
  - SEC-15: lock the group before the membership check.
- **Low findings:**
  - SEC-16: the dynamic SMS receiver requires `BROADCAST_SMS`;
  - SEC-17: an expense of a bill or recurring item can't be deleted directly.

**Partly fixed:**
- **SEC-18:** the root `.gitignore` now ignores `.env`, but `flutter_dotenv` still ships `.env`
  as an APK asset. It holds only public values.
- **SEC-19:** greetings are stripped from SMS merchants, but an unpunctuated "Sayin AD SOYAD
  MIGROS…" still fails.
- **SEC-20:** the `scan-receipt` handler is wrapped in try/catch. Deferred: magic-byte MIME
  check, the prompt-injection note, and a body cap / Bearer check.
- **SEC-21:** `..` is refused in paths, the photo path is frozen, the scan log is closed, and
  `valid_reminder_times` is revoked from `anon`. Deferred: a `join_group` rate limit.

**Deferred, and why (from the audit doc):**
- **SEC-06 (Yüksek):** the release APK is signed with the debug keystore. A release keystore
  is needed "before publishing".
- **SEC-10 (Orta):** receipt and bill photos with PII go to the Gemini **free tier**. Choosing
  a paid tier and writing a KVKK aydınlatma metni are "a decision outside the code".
- **SEC-22 (Düşük):** Brandfetch and Google Fonts see the IP address. Needs a privacy notice.

All attacks fixed in the database are tried again in `rls_check.sql`, and each must be refused.
SEC-15 is checked by reading the functions' text. SEC-20 is covered by the Deno tests.

## 7. Testing

| Kind | Count | What it tests | Last recorded run |
|---|---|---|---|
| Flutter tests (`mobile/test`, 72 files) | **625** (`flutter test`) | Pure logic (money format, AmountEntry, receipt math and discount split, budget progress, reminder planner, SMS parser incl. the Turkish-format rule in English, equal split, l10n key parity and resolution order). Notifiers with fake repositories. Widget and screen tests through `pumpApp` with a fake backend, incl. English smoke tests. All run offline | 625 passed, 2 Jan 2027; `flutter analyze`: no issues |
| `supabase/tests/rls_check.sql` | **195** checks | Runs in the SQL Editor as test users A/B/C with RLS on. Allowed and forbidden reads and writes per table, every function's rules and error codes, the 0026 attack cases, balances and splits to the kuruş. Everything is rolled back | 195 / 195 after 0028 (task 51a), reported by the developer and now recorded in `docs/progress.md`. Before that: 192 / 192 on a local Postgres 17 (task 46) |
| Deno tests (`supabase/functions/*/*_test.ts`) | **88** `Deno.test` cases: scan-receipt 64 (receipt 31, bill 16, amounts 9, handler 8), monthly-report 24 (handler 14, report 10) | Amount parsing, dates and the year fix, the receipt and bill contracts, privacy cleaning, handler flows with fake DB/model (auth, path, limits, claim before model, errors), report aggregation, privacy whitelist, number check (TR + EN), retry, refund, language | Last recorded: 84 passing (task 46). The 51c tests were written but **not run**: Deno is not installed on the dev machine, and `npx deno@2.9.6` failed there on 2 January 2027 |
| `scan_accuracy.mjs` | 9 real receipts (3 A101, 3 BİM, 3 ŞOK; one "ŞOK" photo is a Migros receipt), against the deployed function | Read as ok, items add up to the total, date found, time. Also bill checks when `receipt-photos/bills/` exists | See below |

**Flutter count, checked again:** `flutter test` was run again on 2 January 2027 while this
file was updated: "+625: All tests passed!" (about 1 min). There are 618 `test(` /
`testWidgets(` calls in the source; some tests are generated in loops, so the run reports 625.

**Scan accuracy (`docs/progress.md`, both runs on 11 December 2026, Gemini 3.5 Flash-Lite free tier):**

| Measure | Run 1 (baseline) | Run 2 (after fixes) |
|---|---|---|
| Read as ok | 7 / 9 (78 %) | 9 / 9 (100 %) |
| Date found | 0 / 9 | 8 / 9 |
| Items add up to the total | 5 / 7 (71 %) | 6 / 9 (67 %) |
| Average time | 3.5 s | 4.0 s |

Fixes between the runs:
- the 2-year date rule was removed (all 9 receipts are from 2024);
- the SDK retry was turned on for 408/429/5xx (two `api_503` failures came from the free tier);
- prompt rules were added for the "Ürün İndirimleri" block, look-alike digits and weight lines.

The remaining mismatches after run 2 all come from photo quality:
- A101_3: a 350×350 px photo;
- A101_2: crumpled paper;
- sok_2: a faded receipt from 2015.

Bill accuracy results: UNKNOWN (none recorded).

## 8. Diagrams

### System architecture

```mermaid
flowchart LR
  subgraph Phone["Android phone — Flutter app (Riverpod, go_router)"]
    UI["Screens<br/>presentation/"]
    P["Providers<br/>(Notifier / AsyncNotifier)"]
    R["Repositories<br/>data/"]
    SMS["SMS parser (Dart)<br/>on-device only"]
    BG["BankSmsReceiver.kt<br/>+ headless Flutter engine"]
    LN["Local notifications<br/>(reminders, bank, approvals)"]
    UI --> P --> R
    BG --> SMS --> LN
    P --> LN
  end

  subgraph Supabase["Supabase"]
    AUTH["Auth<br/>(email + 6-digit OTP)"]
    DB[("PostgreSQL<br/>19 tables, RLS,<br/>security-definer functions")]
    ST[("Storage<br/>private 'receipts' bucket")]
    subgraph EF["Edge Functions (Deno), run as the user"]
      SR["scan-receipt"]
      MR["monthly-report"]
    end
  end

  GEM["Google Gemini API<br/>gemini-3.5-flash-lite"]
  BF["Brandfetch CDN<br/>(merchant logos)"]

  R -- "supabase_flutter: REST / RPC" --> DB
  R -- "sign up / OTP / session" --> AUTH
  R -- "upload photo" --> ST
  R -- "invoke" --> SR
  R -- "invoke {month, language}" --> MR
  SR -- "download photo as user" --> ST
  SR -- "claim / finish scan" --> DB
  SR -- "image + prompt + JSON schema" --> GEM
  MR -- "totals, claim / save / refund" --> DB
  MR -- "numbers only + prompt" --> GEM
  UI -. "logo image (memory cache only)" .-> BF
```

### ER diagram (main tables)

```mermaid
erDiagram
    profiles ||--o{ expenses : "pays"
    profiles ||--o{ expense_shares : "owes"
    profiles ||--o{ group_members : "is"
    profiles ||--o{ receipts : "scans"
    profiles ||--o{ bills : "creates"
    profiles ||--o{ recurring_expenses : "creates"
    profiles ||--o{ budgets : "sets"
    profiles ||--o{ bank_transactions : "receives"
    profiles ||--o{ ai_insights : "gets"
    groups ||--o{ group_members : "has"
    groups ||--o{ expenses : "shares"
    groups ||--o{ bills : "shares"
    groups ||--o{ recurring_expenses : "shares"
    groups ||--o{ settlements : "records"
    groups ||--o{ ledger_entries : "has"
    expenses ||--o{ expense_shares : "split into"
    receipts ||--|{ receipt_items : "contains"
    receipts ||--o{ expenses : "creates"
    bills |o--o| expenses : "paid as"
    recurring_expenses ||--o{ expenses : "generates"
    expenses |o--o{ bank_transactions : "matched by"
    expenses |o--o{ settlements : "line paid"
    ledger_entries |o--o| settlements : "line paid"
    categories ||--o{ expenses : "classifies"
    categories ||--o{ receipt_items : "classifies"
    budgets ||--|{ budget_categories : "covers"
    categories ||--o{ budget_categories : "limited by"

    profiles { uuid id PK
      text display_name
      bigint monthly_income_kurus
      text language }
    groups { uuid id PK
      text name
      text invite_code UK
      timestamptz closed_at }
    group_members { uuid group_id PK
      uuid user_id PK
      group_role role
      timestamptz left_at }
    expenses { uuid id PK
      uuid user_id FK
      uuid created_by FK
      uuid group_id FK
      uuid category_id FK
      bigint amount_kurus
      expense_source source
      uuid receipt_id FK
      uuid bill_id FK
      uuid recurring_id FK
      text approval }
    expense_shares { uuid expense_id PK
      uuid user_id PK
      bigint share_kurus
      text approval }
    receipts { uuid id PK
      uuid user_id FK
      text merchant_name
      bigint total_kurus
      bigint discount_kurus
      text image_path }
    receipt_items { uuid id PK
      uuid receipt_id FK
      uuid category_id FK
      bigint total_kurus
      boolean is_shared }
    bills { uuid id PK
      uuid user_id FK
      uuid group_id FK
      bill_type type
      bigint amount_kurus
      date due_date
      uuid paid_by FK }
    recurring_expenses { uuid id PK
      uuid group_id FK
      uuid payer_id FK
      bigint amount_kurus
      smallint day_of_month }
    settlements { uuid id PK
      uuid group_id FK
      uuid from_user_id FK
      uuid to_user_id FK
      bigint amount_kurus
      uuid expense_id FK
      uuid ledger_entry_id FK }
    ledger_entries { uuid id PK
      uuid group_id FK
      uuid creditor_id FK
      uuid debtor_id FK
      bigint amount_kurus
      text approval }
    categories { uuid id PK
      uuid user_id FK
      text key UK
      text name }
    budgets { uuid id PK
      uuid user_id FK
      bigint limit_kurus }
    budget_categories { uuid user_id PK
      uuid category_id PK
      uuid budget_id FK }
    bank_transactions { uuid id PK
      uuid user_id FK
      text merchant_raw
      bigint amount_kurus
      text fingerprint
      bank_tx_status status
      uuid expense_id FK }
    ai_insights { uuid id PK
      uuid user_id FK
      date month
      text text }
```

Left out of the diagram: `receipt_scans`, `ai_report_runs`, `shopping_list_items`, and the
`settlements` → `profiles` links.

## 9. Known limitations and future work (already written in the docs)

From `docs/progress.md` ("Not done yet"), `docs/database.md` and `docs/security-audit.md`:

**Ortak Ev**
- No live updates (no Supabase Realtime). Another member's change shows after pull to refresh,
  on reopen or on resume.
- After leaving a group, its expenses are no longer visible to me (RLS: current members only).
  Earlier months' totals drop by my old shares, and the group's bills disappear.
- Group settings: renaming a group and getting a new invite code by hand aren't in the app.
- A group expense can't be edited (only deleted, by the payer).
- The shopping list (optional) is left out of the app. The table exists.
- Shared rent counts without approval (SEC-02, accepted).

**Recurring items, bills, reminders**
- Months in which nobody opened the app are not recorded afterwards. A Supabase scheduled job
  (`pg_cron`) is planned (database.md decision 8).
- Personal recurring items can't be edited or stopped in the app.
- Bills can't be edited or deleted in the app.
- **No server push (FCM).**
  - Another member paying a group bill cancels my reminder only when my app next opens.
  - Approvals are announced by a local notification on start or resume.
  - Real push needs FCM and a server function.
- Reminders are inexact: Android may delay them by a few minutes.
- At most 60 alarms are scheduled, and recurring items are scheduled 2 months ahead.
- Some phones may still delay reminders even after the battery and autostart settings.
  `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` is restricted on Google Play.
- iOS has no notification or background flow.

**Receipt scanning and AI**
- Gemini free tier: Google may use the photos to improve its products (decision 12, SEC-10).
  For production, switch to the paid tier; no code change is needed.
- AI scanning picks only built-in categories.
- A receipt photo is visible only to its owner, so on another member's receipt it is hidden.
- Merchant logos need the network (Brandfetch, memory cache only).
- The AI monthly report ignores combined limits, and custom categories are counted as "Diğer"
  there.

**Bank SMS**
- Only the Ziraat format is verified; the other banks' rules are unverified.
- Bank *app* notifications are not read (that would need a notification-listener service).
- When the app is closed, a bank SMS only shows a notification. The candidate is added when the
  app opens.
- Two identical purchases on one day from a bank whose SMS has no date become one suggestion.
- `READ_SMS` / `RECEIVE_SMS` are restricted on Google Play. They are fine for the sideloaded APK,
  and there is an SMS-free build flavor (`--dart-define=SMS=false`, commit `ae8be08`).

**Delete and edit**
- Undo exists only for a deleted plain personal expense.
- A receipt expense can't be edited, only deleted.
- A deleted bank expense's SMS isn't suggested again.

**Auth and profile**
- Google sign-in shows "Yakında".
- There is no deep link.
- Profile photo, changing the email and changing the password from Profil are not done.
- If the app is killed on the "Yeni şifre" step, the user is signed in at the next start.
- Income is a single monthly amount, not separate entries.

**Before publishing**
- Release keystore (SEC-06).
- KVKK aydınlatma metni and the Gemini tier (SEC-10).
- Privacy notice for Brandfetch and Google Fonts (SEC-22).
- `.env` still ships as an APK asset (SEC-18; it holds only public values).
- Rate limit for `join_group` (SEC-21).
- The macOS, Linux and Windows runners still say `com.example` (not built).

**Optional ideas listed in the docs**
- Price comparison across markets: `receipt_items.normalized_name` already exists.
- Incoming transfers as income ("Gelirler").
- The web admin panel (postponed).
- Arabic as a third language: the language code is written so that more than two languages can
  be added.

**Removed from `docs/progress.md` "Not done yet" because they are done** (27 December 2026 and
2 January 2027; don't quote them as limitations):
- "Only equal split": custom splits came in task 38 (0019).
- "Şifremi unuttum only shows Yakında": built in task 48.
- "Dil row is display only": built in task 51a.
- "Custom categories are disabled": built in task 39 (0020).
- "A rejected bill that its payer also added… needs a way to undo it later": fixed in task 50
  (0027).
- "Audit findings not done: … app-side SEC-11, 12, 16": fixed in `1c91a9a` (SEC-18 and 19 are
  partly fixed).
- "No undo for 'Ödendi' (settlements)": the creditor can untick a Hesap defteri line
  (`ledger_screen.dart:218` calls `setLedgerLinePaid(…, paid: !line.paid)`, i.e.
  `set_line_paid(…, false)`).
- "Reminders: the in-app card and phone notifications": built in tasks 29 and 35.
