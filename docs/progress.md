# Progress

Last updated: 18 November 2026

## Done (tasks 1–14)

All screens follow `docs/design/`. Money is stored as integer kuruş everywhere.
`flutter analyze` reports no issues and all 155 tests pass (offline, with fake backends).

| # | Task | Commit | What it includes |
|---|---|---|---|
| 1 | Foundation | `7ef6c33` | Theme from design-system.md (`AppColors`, `AppTextStyles`, `AppSpacing`, `ThemeData`). go_router with all routes, plus the shared bottom nav with the raised "+" button. Packages: google_fonts, flutter_riverpod, go_router. |
| 2 | Home (Ana Sayfa) | `3bbab22` | Greeting, balance card, 3 quick actions and "Son harcamalar". Shared widgets: `IconTile`, `ExpenseListTile`, `SectionHeader`, `UserAvatar`. Screens use `SafeArea` with 16px top padding. |
| 3 | Add Expense (Gider Ekle) | `902f8b3` | Amount input in Turkish lira, category chips, date picker (Turkish, via `flutter_localizations`), note, "Sadece bana / Ortak ev". `Expense` model and `ExpenseCategory` enum. `expensesProvider` holds expenses in memory and Home reads from it. Shared widgets: `CategoryChip`, `SegmentedToggle`, `AppIconButton`. |
| 4 | History (Geçmiş) | `9ffa4f8` | Month total, search that handles Turkish letters (`trLower`), filter chips (Tümü / Market / Fatura / Banka / Ortak), and expenses grouped by day (Bugün / Dün / date). The filtering and grouping are pure functions with unit tests. |
| 5 | Onboarding + Login + Register | `77028fd` | 3-slide onboarding with a dot indicator. Login and Register validate input and show Turkish errors, and the password field has a show/hide toggle. `authProvider` signs in with a fake method. A router guard keeps signed-out users on these screens, and the app now starts at `/onboarding`. |
| 6 | Bills (Faturalar) | `95d50fd` | Bills show their status (Ödendi / X gün kaldı / Gecikti). Rent repeats every month, and this month's expense is created automatically without duplicates. "Ödendi olarak işaretle" adds one expense, and "Geri al" (undo) removes it again. The "+" sheet adds a bill or a recurring expense. The reminder toggle saves its on/off state only. |
| 7 | Budget (Bütçe limitleri) | `eac1958` | A monthly limit per category, with spending calculated from `expensesProvider`. Bars and captions for ok, warning (80%) and exceeded, plus a warning banner for the category closest to its limit. A sheet to add, edit or delete limits. After saving an expense, Home shows a SnackBar when that category reaches 80% or goes over its limit. The limit calculations are pure functions with tests. |
| 8 | Profile (Profil) | `fc584c3` | User card with name editing. Monthly income is editable, and Home's balance card updates right away. Links to Budget and Bills. The "Banka mesajlarını oku" switch saves its on/off state only (default off). "Çıkış yap" asks for confirmation. Every data provider watches the current sign-in session (`userSessionProvider`), so all data resets on sign-out or when another user signs in. Editing the name doesn't reset it. |
| 9 | Rebrand to Payım + icon + splash | `36b8d44`, `b6010df` | App renamed to Payım (Android/iOS label, app title, onboarding, docs). Brand designs added (`AppIcon.dc.html`, `SplashB.dc.html`). Launcher icon and Android adaptive icon (`flutter_launcher_icons`), native splash (`flutter_native_splash`), and an animated Flutter splash that draws the split receipts with a `CustomPainter`. Both packages are dev dependencies only. |
| 10 | Seamless splash handoff | `54439b9` | The first Flutter frame matches the native splash exactly (`SplashGeometry`, with tests), so there is no jump. The receipt animates into the split-receipts layout, then the wordmark fades in. Splash → Onboarding/Home is a fade instead of a hard cut. The native splash has the same size on all Android versions (240 dp), and the launcher icon's receipt is larger. |
| 11 | Real authentication (Supabase step 1) | — (not committed) | Packages: `supabase_flutter`, `flutter_dotenv`. URL + publishable key from gitignored `mobile/.env` (`.env.example` committed); `SupabaseConfig` refuses a secret/service_role key. `AuthRepository` (Supabase / fake for tests) behind `authProvider`: sign up with `display_name` metadata (the 0002 trigger fills `profiles`), sign in, sign out, auth events drive the router guard, the session survives restarts. Supabase errors → `AuthFailureKind` → Turkish messages (wrong password, email used, weak password, no internet, email not confirmed, too many tries). With "Confirm email" on, Register says so and opens Giriş. Name and monthly income are read from and saved to `public.profiles` (`profileProvider`); the sheets close only after saving and show an error otherwise. Release builds got the `INTERNET` permission. |
| 12 | Bottom sheets above the navigation bar | — (not committed) | Fix: on Android with 3-button navigation the last button of every sheet was behind the nav bar (the app is edge-to-edge and `useSafeArea` only protects the top). New shared `showAppBottomSheet` (`core/widgets/app_bottom_sheet.dart`) lifts the content by the keyboard or the nav bar, whichever is taller; all 5 sheets use it. Widget test with a bottom view padding, plus a control test that shows the old behaviour. |
| 13 | Expenses, bills, rent on Supabase (step 2) | — (not committed) | `ExpenseRepository` and `BillsRepository` (Supabase + in-memory fakes for tests); `expensesProvider`, `billsProvider`, `recurringExpensesProvider` are `AsyncNotifier`s that load the user's personal rows and save before changing the list. Categories mapped by `key` (`CategoryLookup`; unknown key → new `ExpenseCategory.diger`). Migration 0009: `mark_bill_paid` / `undo_bill_paid` (bill + expense in one transaction). Rent: this month's missing expense inserted with upsert-ignore-duplicates on `unique (recurring_id, recurring_month)`. Sample seeds removed from the app (now test data only); new users start empty with "Henüz harcama yok" on Home/History. Shared `AsyncStateView`: loader on first load, Turkish error + "Tekrar dene"; no automatic retries. Saves show errors inline (never a SnackBar over the button). "Ortak ev" disabled with a hint until groups exist (`OwnerToggle`). `logError` prints the original error in debug builds only (repositories, auth, profile). |
| 14 | Amount field like bank transfers | — (not committed) | `AmountInputCard` (Gider Ekle, income, bill/rent sheet, budget limit) has a lira zone and a kuruş zone: digits build the lira part (5 → ₺5,00, 5000 → ₺5.000,00); tapping ",00" or the comma/dot key moves to kuruş (",2" + grey "0" = 20 kuruş, then ",25"); tapping the lira part goes back; Backspace deletes in the active zone and, with no kuruş left, returns to lira. No leading zeros, max ₺10.000.000. Rules in the pure `AmountEntry` (`core/utils/amount_entry.dart`, unit-tested); keystrokes come from a hidden field with a sentinel character (so Backspace works on "empty"). Active zone in primary with a blinking caret, untouched parts grey, primary 2px border while focused, no selection or handles, decimal numeric keyboard. A pre-filled value (e.g. income ₺22.000) is edited by deleting first, like bank apps. `KurusInputFormatter` removed. |

## Not done yet

### From the Bills task
- "Ortak (3 kişi)": the number of people in the house needs the groups feature, so it shows only "Ortak" for now.
- Reminder notifications: the "Son ödeme günü hatırlat" switch saves its state but sends nothing.
- Months the app wasn't opened in: their recurring expenses aren't created afterwards. A Supabase scheduled job should do this later.
- Editing or deleting bills.
- While the app stays open, a recurring expense that becomes due is only created at the next start or when another recurring item is added.

### Earlier items still open
- **Backend:** auth, profile, expenses, bills and recurring expenses use Supabase. Still in memory: budget limits (every user starts with the 4 sample limits), the bank and bill-reminder switches — next Supabase step.
- **Shared ("Ortak ev"):** disabled until groups exist; every saved expense/bill is personal.
- **Deleting expenses:** `expensesProvider.remove` exists, but there's no button for it yet.
- **Auth:** Google sign-in and "Şifremi unuttum" only show "Yakında". There is no deep link yet, so the email-confirmation link opens the browser, not the app.
- **New accounts start with ₺0 income** (database default) until the user enters it on Profil.
- **Income:** income can be edited but is a single monthly amount, not separate entries, so History has no "Maaş" income row.
- **Categories:** custom categories ("+ Yeni" on Gider Ekle) are disabled.
- **Receipt items:** the "6 ürün" count in History subtitles comes with receipt scanning.
- **Icons:** Material icons are used instead of the mockups' SVG icons (that would need `flutter_svg`).
- **Placeholder screens:** Scan, ScanResult, Groups, GroupDetail, BankAlert and Report still show a placeholder.

### From the Budget and Profile tasks
- Shared expenses count in full toward a category's budget; counting only the user's share needs groups.
- "Bildirimler" and "Dil" rows on Profile are display only.
- Bank message reading and its Android permission flow (the switch saves its state only).
- Profile photo, changing email or password.

### Before publishing
- **applicationId:** Android still uses `com.example.mobile` (`applicationId` and `namespace` in `android/app/build.gradle.kts`). Change it to a real ID (e.g. `com.<name>.payim`) before publishing; Google Play rejects `com.example.*`. The iOS bundle ID needs the same change.

## Database design (done, not committed)

[`docs/database.md`](database.md) describes the full Supabase schema for all 5 phases: 15 tables
(money as `bigint` kuruş), views for group balances and monthly category totals, DB functions
(`add_group_expense`, `join_group`…), a Mermaid ER diagram, Row Level Security rules in plain words,
the provider → table mapping and 11 accepted decisions (e.g. shared expenses need a group, equal split
with leftover kuruş to the payer, receipts with "Ben" and "Ortak" items become two expenses,
raw bank SMS never leaves the device).

## SQL migrations (written, not committed, not yet run)

`supabase/migrations/0001`–`0006` turn `docs/database.md` into SQL for all 15 tables at once:
schema, sign-up → profile trigger, functions and views, RLS on every table, the private
`receipts` bucket and the 10 built-in categories. Added while writing them (and reflected in
database.md): the owner leaving passes ownership to the longest-standing member, and the last
member leaving closes the group (`closed_at`); `profiles` is owner-only and co-members' names
come from `group_member_profiles()`; guard triggers for column rules RLS can't express.
`supabase/README.md` explains the run order and has an RLS checklist (4 test users).
`supabase/tests/rls_check.sql` runs 35 checks automatically as test users A, B and C,
shows a pass/fail table and rolls back all test data.

**First run (0001–0006 applied): 17 / 33 passed.** Every insert into `expenses` failed with
"infinite recursion detected in policy" (expenses' insert policy read `receipts`, whose read
policy read `expenses`). The other failures followed from it: setup stopped before the test
group was created. Fixed in `0007_fix_rls_recursion.sql` with security definer helpers
(`can_read_expense`, `owns_receipt`, `can_read_receipt`, …), and two receipt checks were added
to the test.

**Second run (0007 applied): 19 / 35 passed.** The recursion was gone, but saving a receipt with
`INSERT … RETURNING` failed: RETURNING makes Postgres apply the SELECT policy to the new row, and
0007's `can_read_receipt(id)` looked the receipt up by id before it was visible. Fixed in
`0008_fix_receipts_returning.sql` (`user_id = auth.uid() or can_read_receipt(id)`); the other
0007 policies were checked and only look up rows that already exist. Next: run 0008, then the
test again (expected 35 / 35).
There was no local Postgres, so the SQL hasn't been executed anywhere yet.

## Next step: Supabase step 3 — budget limits and switches

Expenses, bills and rent are done (task 13). First:
- Run `0009_bill_payment_functions.sql` in the SQL Editor, then `supabase/tests/rls_check.sql`
  (expected 38 / 38).
- On the phone: new account → empty Home/History; add an expense → row in `expenses`;
  restart → still there; add rent → one expense, restart → still one; pay a bill and undo it.

Then step 3, same pattern: `budgetLimitsProvider` → `public.budget_limits` (no more sample
limits), and the bank / bill-reminder switches → `profiles`. Propose the plan first.

Receipt scanning (Fiş Tarama, `Scan.dc.html` / `ScanResult.dc.html`) comes after this; deciding where the AI reading runs is easier once Supabase edge functions are available.
