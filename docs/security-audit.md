# Security Audit — Payım

**Date:** 16 December 2026  
**Mode:** Read-only static audit (no live database queries, no code changes)  
**Scope:** `supabase/migrations/0001–0025`, `supabase/functions/`, Storage (`receipts`), `mobile/lib/`, `mobile/android/`, `pubspec.lock` / `deno.lock`

---

## Summary

| Severity | Count |
|---|---:|
| **Kritik** | 2 |
| **Yüksek** | 4 |
| **Orta** | 9 |
| **Düşük** | 7 |
| **Total** | **22** |

---

## Status after fixes (16 December 2026)

The database and Edge Function findings were fixed in
`supabase/migrations/0026_security_fixes.sql` and `supabase/functions/scan-receipt/` (task 46),
and the app/repo findings were fixed in `mobile/` and `.gitignore`. Each DB fix has cases in
`supabase/tests/rls_check.sql` that try the attack (the SEC-15 case reads the functions' text,
because one session cannot race itself; SEC-20 is covered by the Deno tests). The findings below
describe the state **before** the fixes; each has a **Status** line.

| Status | Count | Findings |
|---|---:|---|
| **Fixed** | 15 | SEC-01, SEC-02, SEC-03, SEC-04, SEC-05, SEC-07, SEC-08, SEC-09, SEC-11, SEC-12, SEC-13, SEC-14, SEC-15, SEC-16, SEC-17 |
| **Partly fixed** | 4 | SEC-18, SEC-19, SEC-20, SEC-21 |
| **False positive** | 0 | — |
| **Deferred** | 3 | SEC-06, SEC-10, SEC-22 |

**Remaining risk:** shared rent / recurring items are charged without approval (see SEC-02).

---

## Findings

### Kritik

#### SEC-01 — Unilateral `settlements` Insert Allows Debt Erasure & Balance Forgery
- **Status:** **Fixed.** The direct insert policy on `settlements` is gone. Only `set_line_paid()`, called by the person who is owed, records a payment. Forged rows made before 0026 are not removed.
- **Severity:** Kritik
- **Confidence:** Emin
- **Location:** `supabase/migrations/0022_ledger.sql:353-366`, `supabase/migrations/0024_approval.sql:225-234`, `supabase/migrations/0024_approval.sql:308-314`
- **Attack path:**
  1. Attacker is a current member of a group where they owe money (e.g., `net_kurus = -50000`).
  2. Attacker calls the Supabase REST API directly to `INSERT` a row into `public.settlements` with `created_by = auth.uid()`, `from_user_id = auth.uid()`, `to_user_id = <victim_id>`, `amount_kurus = 50000`, and `expense_id = null`, `line_part = null`, `ledger_entry_id = null`.
  3. The row is accepted without any approval from `to_user_id`. Both `group_balances` and `my_pair_balances` immediately count it, zeroing the attacker's debt (or fabricating a positive credit balance if `amount_kurus` is larger).
  4. Attacker can then immediately call `leave_group()` or `reset_everything()`, bypassing `settle_before_leaving` / `settle_before_reset`.
  5. The victim (`to_user_id`) cannot delete the fraudulent row because `"settlements: creator deletes"` requires `created_by = auth.uid()`.
- **Why it works:** `"settlements: payer or receiver creates"` (`0022_ledger.sql:353-366`) allows either `from_user_id = auth.uid()` or `to_user_id = auth.uid()` to insert unlinked settlements directly, and `settlements` has no approval state.
- **Suggested fix:** Drop direct `INSERT` on `public.settlements` for `authenticated` (since linked settlements already go through `set_line_paid()`), or restrict unlinked inserts strictly to the receiver (`to_user_id = (select auth.uid())`) or an approval-gated RPC.

#### SEC-02 — Approval System Bypass via `add_group_expense` with `p_bill_id`
- **Status:** **Fixed (one remaining risk).** `add_group_expense()` refuses bill and recurring ids (`bill_or_recurring_not_allowed`); the private `create_group_expense()` is not callable by the app. A group bill **paid by the person who added it** now waits for the other members, like a manual expense; a bill someone else pays still counts at once. **Remaining risk (accepted):** shared rent / recurring items still count without approval. Only the group owner can create one, so a dishonest owner could charge members that way.
- **Severity:** Kritik
- **Confidence:** Emin
- **Location:** `supabase/migrations/0024_approval.sql:74-117`, `supabase/migrations/0003_functions_views.sql:249-336`, `supabase/migrations/0004_rls.sql:249-254`
- **Attack path:**
  1. Attacker (any current group member) inserts a row into `public.bills` for `group_id` via `"bills: create"` (`0004_rls.sql:249-254`), e.g., for ₺1.
  2. Attacker calls `add_group_expense(p_group_id, ..., p_amount_kurus => 10000000, p_bill_id => <bill_id>)` directly via RPC.
  3. `add_group_expense()` only checks that `p_bill_id` exists in `p_group_id` — it does not verify that `p_amount_kurus` matches `bills.amount_kurus` or that it was invoked by `mark_bill_paid()`.
  4. `share_approval_on_insert()` (`0024_approval.sql:106`) sees `v_e.bill_id is not null` and immediately sets `approval = 'approved'` for every member's share, inflating everyone's debt to the attacker without their approval.
  5. (A group owner can do the same using `p_recurring_id` with an arbitrary `p_amount_kurus`.)
- **Why it works:** `add_group_expense()` is `SECURITY DEFINER`, granted to `authenticated`, and trusts caller-supplied `p_bill_id` / `p_recurring_id`, while `0024_approval.sql` exempts any expense with non-null `bill_id` or `recurring_id` from member approval.
- **Suggested fix:** Reject non-null `p_bill_id` / `p_recurring_id` in public-facing `add_group_expense()` (or move internal bill/recurring expense creation into a private helper revoked from `authenticated`), and consider requiring approval (or owner-only creation) for group bills as well.

---

### Yüksek

#### SEC-03 — Cross-User Private Receipt IDOR & Bill/Recurring DoS via `expenses` `UPDATE`
- **Status:** **Fixed.** `guard_expense_update()` refuses any change of `receipt_id`, `bill_id`, `recurring_id` and `recurring_month` (`expense_links_cannot_change`).
- **Severity:** Yüksek
- **Confidence:** Emin
- **Location:** `supabase/migrations/0004_rls.sql:149-158`, `supabase/migrations/0007_fix_rls_recursion.sql:70-92`, `supabase/migrations/0025_notifications.sql:123-147`, `supabase/migrations/0014_data_reset.sql:48-85`
- **Attack path:**
  1. Attacker owns any group expense (or personal expense).
  2. Attacker runs `UPDATE public.expenses SET receipt_id = '<victim_receipt_uuid>' WHERE id = '<own_group_expense_id>'`.
  3. Neither `"expenses: creator updates"` nor `guard_expense_update()` checks `owns_receipt(new.receipt_id)` or freezes `receipt_id`.
  4. Because `can_read_receipt()` (`0007_fix_rls_recursion.sql:70-92`) grants `SELECT` on `receipts` and `receipt_items` whenever the receipt is linked to a group expense in a group the caller belongs to, the attacker (and their group) can now read the victim's private receipt header and line items. It also prevents `reset_personal_data()` from deleting the victim's receipt.
  5. Similarly, updating `bill_id` or `(recurring_id, recurring_month)` to another user's UUID hits the unique constraints (`expenses_bill_unique`, `expenses_recurring_month_unique`), blocking the victim from paying that bill or recording that recurring expense, and acts as a UUID existence oracle via FK error vs. success.
  6. Updating `receipt_id` on an already-paid group receipt expense also breaks `group_ledger()` line keys (`e:<id>:<item_id>` → `e:<id>:all`).
- **Why it works:** `guard_expense_update()` (`0025_notifications.sql:123-147`) only protects `user_id`, `group_id`, `created_by`, group `amount_kurus`, and approval columns — `receipt_id`, `bill_id`, `recurring_id`, and `recurring_month` are left mutable.
- **Suggested fix:** In `guard_expense_update()`, forbid any change to `receipt_id`, `bill_id`, `recurring_id`, and `recurring_month` (`is distinct from old.*`).

#### SEC-04 — Bill Creator Can Delete Another Member's Paid Group Expense via `ON DELETE CASCADE`
- **Status:** **Fixed.** A paid bill cannot be deleted, and `expenses.bill_id` is `ON DELETE SET NULL`. Not `RESTRICT`: that would block deleting the account of the person who added the bill.
- **Severity:** Yüksek
- **Confidence:** Emin
- **Location:** `supabase/migrations/0001_schema.sql:201`, `supabase/migrations/0004_rls.sql:267-272`
- **Attack path:**
  1. Attacker creates a group bill (`bills.user_id = attacker`).
  2. Victim (another member) pays the bill via `mark_bill_paid()`, creating a group expense owned by Victim (`expenses.user_id = victim`, `bill_id = <bill_id>`) and shares owed to Victim.
  3. Attacker directly deletes the bill row via `"bills: creator deletes"` (`0004_rls.sql:267-272`).
  4. Because `expenses.bill_id` has `ON DELETE CASCADE` (`0001_schema.sql:201`) and PostgreSQL FK cascades run as table owner (bypassing RLS on `public.expenses`), Victim's group expense and its `expense_shares` are silently deleted — erasing the debt owed to Victim and bypassing `only_payer_can_undo`.
- **Why it works:** `"bills: creator deletes"` does not check `paid_at is null`, and `expenses.bill_id` cascades deletes.
- **Suggested fix:** Add `and paid_at is null` to `"bills: creator deletes"` (and change `expenses.bill_id` FK to `ON DELETE RESTRICT` or `ON DELETE SET NULL`).

#### SEC-05 — TOCTOU Race Condition & Silent Insert Failure Bypass 30 Scans/Day Limit (`scan-receipt`)
- **Status:** **Fixed.** `claim_receipt_scan()` counts and reserves the scan under an advisory lock **before** Gemini is called; `finish_receipt_scan()` writes the result. The Edge Function checks every returned error. Needs the new `scan-receipt` deployed.
- **Severity:** Yüksek
- **Confidence:** Emin
- **Location:** `supabase/functions/scan-receipt/index.ts:71-122`, `supabase/migrations/0010_receipt_scanning.sql:67-79`
- **Attack path:**
  1. Attacker uploads one small image to their `receipts/{uid}/` folder.
  2. While `receipt_scans_today()` is `< 30`, attacker sends N concurrent `POST /scan-receipt` requests in parallel.
  3. Every request reads `scansToday < 30` at line 72, downloads the image, and invokes Gemini (up to 40 s latency) before any row is inserted into `receipt_scans` at line 109. All N requests pass the limit and consume shared Gemini quota/billing.
  4. Additionally, `log()` (`index.ts:87-98`) returns a Supabase insert promise whose `{ error }` is never checked at lines 101, 109, 117, or 120; if the insert fails silently, the response still succeeds without incrementing the user's quota.
- **Why it works:** Unlike `monthly-report` (which uses `claim_ai_report_run` with `pg_advisory_xact_lock` *before* calling Gemini), `scan-receipt` checks the count without locking and only logs after Gemini responds.
- **Suggested fix:** Add a `SECURITY DEFINER` RPC `claim_receipt_scan()` with `pg_advisory_xact_lock(hashtext('receipt_scans:' || v_uid::text))` that checks the daily count and inserts a pending row *before* calling Gemini, then updates status/tokens afterward. Check `{ error }` on all DB calls.

#### SEC-06 — Android Release Build Signed with Debug Keystore
- **Status:** **Deferred.** Release keystore: before publishing.
- **Severity:** Yüksek
- **Confidence:** Emin
- **Location:** `mobile/android/app/build.gradle.kts:38-42`
- **Attack path:**
  1. Release APKs built with `flutter build apk --release` are signed using the publicly known default Android debug keystore (`signingConfigs.getByName("debug")`).
  2. Because Payım is distributed via sideloaded APK (`AndroidManifest.xml:11-12`), an attacker with the standard debug key can sign a trojanized APK with the same `applicationId` (`com.majedshahen.payim`) and install it as an update over the legitimate app, inheriting the user's Supabase session tokens and granted `READ_SMS` / `RECEIVE_SMS` permissions.
- **Why it works:** `buildTypes.release` uses `debug` signing as a placeholder.
- **Suggested fix:** Generate a private release keystore, store its credentials in a gitignored `key.properties` (or CI secrets), and configure `signingConfigs.release` for release builds.

---

### Orta

#### SEC-07 — Direct `receipt_items` Writes Mutate Approved/Paid Group Receipts
- **Status:** **Fixed.** The write policies on `receipt_items` are gone. So is direct delete on `receipts`, which the finding did not mention: it removed the items by cascade, so it was the same attack.
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `supabase/migrations/0007_fix_rls_recursion.sql:185-205`, `supabase/migrations/0023_receipt_payer.sql:295-305`, `supabase/migrations/0024_approval.sql:495-579`
- **Attack path:**
  1. User A scans a receipt paid by User B (`0023_receipt_payer.sql`), so User A owns the `receipts` row (`receipts.user_id = A`).
  2. After approval or after User B marks a receipt item line paid in `Hesap defteri`, User A directly `INSERT`/`UPDATE`/`DELETE`s rows in `public.receipt_items` via RLS (`owns_receipt(receipt_id)`).
  3. Because `group_ledger()` dynamically computes line keys (`e:<exp>:<item_id>`) and splits from `receipt_items`, deleting or altering a paid item orphans the existing settlement and generates new unpaid lines (or skews `monthly_category_totals` for all group members).
- **Why it works:** Direct write RLS policies on `receipt_items` only check `owns_receipt(receipt_id)` without checking whether the receipt is linked to a group expense.
- **Suggested fix:** Drop direct `INSERT`/`UPDATE`/`DELETE` policies on `public.receipt_items` (since `save_receipt`, `delete_expense`, and `reset_personal_data` manage them) or block mutations whenever the receipt is linked to any group expense.

#### SEC-08 — Direct `bills` `UPDATE`/`INSERT` Bypasses `undo_bill_paid` and Desyncs Paid State
- **Status:** **Fixed.** The paid state changes only through `mark_bill_paid()` / `undo_bill_paid()`, the amount is fixed while a bill is paid, and a new bill must be unpaid.
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `supabase/migrations/0004_rls.sql:249-265`, `supabase/migrations/0003_functions_views.sql:393-417`
- **Attack path:**
  1. Victim pays a group bill (`paid_by = victim`, `paid_at = now()`).
  2. Any other group member directly runs `UPDATE public.bills SET paid_at = NULL, paid_by = NULL WHERE id = <bill_id>`.
  3. `guard_bill_update()` only checks `new.paid_by <> auth.uid()` when `new.paid_by is not null`, so clearing `paid_at`/`paid_by` succeeds, bypassing `undo_bill_paid`'s `only_payer_can_undo` check and leaving Victim's expense orphaned.
  4. Additionally, the bill creator can `UPDATE amount_kurus` after another member paid it, and `guard_bill_update` does not run on `INSERT` (allowing `paid_by` to be set to another user on insert).
- **Why it works:** Direct `UPDATE` on `bills` is open to all group members and the guard trigger misses the `NULL` reset case, post-payment creator edits, and `INSERT`.
- **Suggested fix:** Block clearing `paid_at`/`paid_by` unless `old.paid_by = auth.uid()` (or route all pay/undo through `SECURITY DEFINER` RPCs and forbid direct updates to `paid_at`/`paid_by`), freeze `amount_kurus` once `old.paid_at is not null`, and require `paid_at is null and paid_by is null` in `"bills: create"`.

#### SEC-09 — AI Report 3/Day Limit Bypassable to 6/Day via `reset_personal_data()` + `refund_ai_report_run()`
- **Status:** **Fixed.** `ai_report_runs.saved_at`: a saved run is never refunded, and one claim saves one report.
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `supabase/migrations/0018_expense_delete_ai_refund.sql:173-249`, `supabase/migrations/0020_custom_categories_budgets.sql:408`
- **Attack path:**
  1. Attacker generates an AI report (1 of 3 counted runs used).
  2. Within 10 minutes, attacker calls `reset_personal_data()`, which deletes all rows from `public.ai_insights` (`0020_custom_categories_budgets.sql:408`).
  3. Attacker then calls `refund_ai_report_run(p_month)` directly via RPC. Because `refund_ai_report_run` checks whether a report succeeded by looking for a row in `public.ai_insights` (`0018:198-203`), it now sees none and refunds the run.
  4. Repeating this yields up to 6 reports/day (the hard `v_attempts >= 6` cap) instead of 3.
  5. Additionally, `save_ai_report()` (`0018:214-249`) does not acquire `pg_advisory_xact_lock(hashtext('ai_report_runs:' || v_uid::text))`, allowing a concurrent `refund_ai_report_run()` + `save_ai_report()` race without resetting data.
- **Why it works:** Run completion is inferred from the mutable `ai_insights` table rather than recorded on `ai_report_runs`, and `save_ai_report()` skips the advisory lock.
- **Suggested fix:** Add a `saved_at timestamptz` column to `public.ai_report_runs`, acquire the same advisory lock in `save_ai_report()`, set `saved_at = now()`, and refuse refunds whenever `saved_at is not null`.

#### SEC-10 — Unredacted PII in Photos Sent to Gemini Free Tier & Incomplete Output Stripping (KVKK)
- **Status:** **Deferred.** Gemini tier and KVKK text: a decision outside the code.
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `supabase/functions/scan-receipt/model.ts:50-56`, `supabase/functions/scan-receipt/bill.ts:133-139`, `supabase/functions/scan-receipt/receipt.ts:194-200`
- **Attack path / Privacy risk:**
  1. Full, uncropped receipt and utility bill photos (which routinely include full name, home address, subscriber/installation numbers, TC kimlik/VKN, and phone numbers) are sent directly to Google's Gemini API on the free tier, where Google's terms allow data use for product improvement / human review (already noted in `docs/progress.md`).
  2. On output, `bill.ts:134` strips `\d{5,}` from `company`, which misses space- or dash-separated numbers (e.g., `0532 123 45 67` or `1234-5678-9012`, where each group has `< 5` digits).
  3. `receipt.ts:194-200` (`cleanName`) does not strip digit runs at all from `merchant`, `raw_name`, or `name`, so if the model copies a VKN, phone number, or card slip number into a receipt field, it passes through to the app and can be stored in `receipts` / `receipt_items` / `expenses`.
- **Why it works:** Regex scrubbing only checks contiguous `\d{5,}` on `bill.company` and is absent on receipt text fields.
- **Suggested fix:** Switch to a paid/zero-data-retention Gemini tier before production and document third-party processing in a KVKK aydınlatma metni. Tighten scrubbing in both `bill.ts` and `receipt.ts` to strip/mask formatted digit sequences (e.g., digits separated by spaces/dashes totaling ≥ 6 digits).

#### SEC-11 — Android `android:allowBackup` Not Disabled (Unencrypted Session Tokens)
- **Status:** **Fixed.** `android:allowBackup="false"` is set in `mobile/android/app/src/main/AndroidManifest.xml:28` (optional `flutter_secure_storage` remains unused).
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `mobile/android/app/src/main/AndroidManifest.xml:24-27`, `mobile/lib/main.dart:37-40`
- **Attack path:**
  1. `supabase_flutter` stores Supabase JWT access and refresh tokens in unencrypted `SharedPreferences` by default.
  2. `<application>` in `AndroidManifest.xml` omits `android:allowBackup="false"`, so Android defaults it to `true`.
  3. On devices with Auto Backup enabled or via `adb backup` (Android < 12), the user's Supabase session tokens can be backed up to Google Drive or extracted over USB.
- **Why it works:** Default Android manifest behavior backs up `SharedPreferences` unless explicitly disabled.
- **Suggested fix:** Add `android:allowBackup="false"` to `<application>` in `AndroidManifest.xml` (and optionally pass a `flutter_secure_storage`-backed `LocalStorage` to `Supabase.initialize`).

#### SEC-12 — Financial Details Exposed on Lock Screen (`NotificationVisibility.public`)
- **Status:** **Fixed.** `_reminders` and `_bank` in `mobile/lib/features/notifications/data/local_notifications.dart:126, 137` both use `NotificationVisibility.private`.
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `mobile/lib/features/notifications/data/local_notifications.dart:119-139`, `mobile/lib/features/bank/background/bank_sms_background.dart:66-71`, `mobile/lib/features/notifications/data/reminder_planner.dart:161-166`
- **Attack path:**
  1. Someone with brief physical glance access to a locked phone sees incoming bank purchase notifications (merchant name + exact TL amount) and bill/rent reminders (bill type, amount, group name) even if the user enabled Android's "Hide sensitive content on lock screen" setting.
- **Why it works:** `_reminders` (`line 126`) and `_bank` (`line 137`) explicitly set `visibility: NotificationVisibility.public`, overriding Android's lock-screen privacy setting (whereas `_approvals` at `line 148` already uses `NotificationVisibility.private`).
- **Suggested fix:** Change `_reminders` and `_bank` to `NotificationVisibility.private`.

#### SEC-13 — Kicked Members Can Re-Join via Static `invite_code`, and Owner Can Delete Group with Unsettled Debts
- **Status:** **Fixed.** `remove_member()` changes the invite code, and a group can no longer be deleted directly. The removed person can still join if someone gives them the new code.
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `supabase/migrations/0003_functions_views.sql:130-164, 218-242`, `supabase/migrations/0004_rls.sql:90-102`
- **Attack path:**
  1. **Re-join after kick:** Every member can read `groups.invite_code` (`0004_rls.sql:90-92`). When the owner calls `remove_member()`, `invite_code` does not rotate and `join_group()` reactivates any row with `left_at is not null`, letting a kicked member immediately rejoin and regain access to all group data.
  2. **Debt erasure via group deletion:** `"groups: owner deletes"` (`0004_rls.sql:100-102`) lets an indebted group owner delete the entire group (cascading all expenses, shares, ledger entries, and settlements) without checking `group_balances`, bypassing `settle_before_leaving`.
- **Why it works:** `remove_member()` does not rotate `invite_code` or record a ban/kick flag; `"groups: owner deletes"` has no balance check.
- **Suggested fix:** Rotate `groups.invite_code` inside `remove_member()` (or store a `kicked_at` column that `join_group()` refuses unless re-invited). Drop direct `DELETE` on `public.groups` (groups already close cleanly when the last settled member leaves via `leave_group()`).

#### SEC-14 — `shopping_list_items` Missing `UPDATE` Guard Allows `added_by` Spoofing & Cross-Group Moves
- **Status:** **Fixed.** `guard_shopping_item_update()` trigger.
- **Severity:** Orta
- **Confidence:** Emin
- **Location:** `supabase/migrations/0004_rls.sql:408-414`
- **Attack path:**
  1. Any group member can `UPDATE public.shopping_list_items` to set `added_by` to any valid `profiles.id` UUID (spoofing who added the item or probing profile UUIDs via FK check), or change `group_id` to another group they belong to, moving another member's item out of the original group.
- **Why it works:** Unlike `expenses`, `bills`, and `recurring_expenses`, `shopping_list_items` has no `BEFORE UPDATE` trigger freezing `group_id` and `added_by`.
- **Suggested fix:** Add a `guard_shopping_item_update()` trigger that forbids changing `group_id` and `added_by`.

#### SEC-15 — Lock-Ordering & Missing-Lock TOCTOU Races on Concurrent Group Balance / Ledger Writes
- **Status:** **Fixed.** The group row is locked before the membership check, also in `add_group_expense_shares()` (same flaw, not in the finding). Correction: the "division by zero" case only raised an error; the real bug was a payer who left mid-call and was missing from the split. Direct deletes of an expense or a settlement still take no group lock; the same person could make the same change just before or after, so the race gains nothing.
- **Severity:** Orta
- **Confidence:** Muhtemel
- **Location:** `supabase/migrations/0003_functions_views.sql:225-232, 275-307`, `supabase/migrations/0022_ledger.sql:788-835`, `supabase/migrations/0024_approval.sql:649-676`
- **Attack path:**
  1. In `add_group_expense()` (`0003:275, 307`), `is_group_member()` is checked *before* locking `public.groups FOR UPDATE`. If the caller leaves/is removed concurrently, `v_count` can be 0 (division by zero) or the payer is excluded from the split, dropping `v_rest` and breaking the zero-sum invariant. Same pre-lock check exists in `remove_member()` (`0003:225, 232`).
  2. `set_line_paid()` (`0024:649-676`) locks `public.groups FOR UPDATE`, whereas `save_ledger_entry()` and `delete_ledger_entry()` (`0022:788-835`) only lock `public.ledger_entries`. Concurrent execution can update `amount_kurus` (resetting `approval = 'pending'`) while `set_line_paid(true)` inserts a settlement for the old amount.
  3. Direct `DELETE` on `expenses` and direct `INSERT`/`DELETE` on `settlements` do not acquire the `groups FOR UPDATE` lock used by `leave_group()` and `reset_everything()`.
- **Why it works:** Locking order is inconsistent across functions that read/write group balances and ledger state.
- **Suggested fix:** Always lock `public.groups FOR UPDATE` *before* checking membership/ownership or mutating ledger entries, and route balance-affecting writes through RPCs that share that lock.

---

### Düşük

#### SEC-16 — Dynamic Foreground SMS `BroadcastReceiver` Omits `BROADCAST_SMS` Sender Permission
- **Status:** **Fixed.** Both `registerReceiver()` branches in `mobile/android/app/src/main/kotlin/com/majedshahen/payim/MainActivity.kt:225, 230` pass `Manifest.permission.BROADCAST_SMS`.
- **Severity:** Düşük
- **Confidence:** Emin
- **Location:** `mobile/android/app/src/main/kotlin/com/majedshahen/payim/MainActivity.kt:205-227`
- **Attack path:** While the manifest-declared `BankSmsReceiver` properly requires `android:permission="android.permission.BROADCAST_SMS"` (`AndroidManifest.xml:71`), the dynamically registered receiver in `MainActivity.kt:220-225` does not specify `Manifest.permission.BROADCAST_SMS`. On OEM builds where `SMS_RECEIVED` is not strictly restricted as a protected broadcast, another installed app could broadcast a spoofed `SMS_RECEIVED` intent while Payım is open to inject fake pending bank transactions.
- **Why it works:** `registerReceiver(r, filter, Context.RECEIVER_EXPORTED)` omits the sender permission parameter.
- **Suggested fix:** Pass `Manifest.permission.BROADCAST_SMS` to `registerReceiver(...)`.

#### SEC-17 — Direct `DELETE` on `public.expenses` Bypasses `delete_expense()` Bill/Recurring Guards
- **Status:** **Fixed.** The delete policy on `expenses` requires `bill_id` and `recurring_id` to be null.
- **Severity:** Düşük
- **Confidence:** Emin
- **Location:** `supabase/migrations/0023_receipt_payer.sql:69-74, 489-529`
- **Attack path:** A user can issue a direct REST `DELETE` on `public.expenses` for their own paid bill expense or recurring expense, bypassing `delete_expense()`'s `bill_expense_use_undo` and `recurring_expense_cannot_delete` errors and leaving the bill marked paid with no backing expense.
- **Why it works:** `"expenses: payer or creator deletes"` does not check `bill_id is null and recurring_id is null`.
- **Suggested fix:** Restrict direct `DELETE` on `public.expenses` to `bill_id is null and recurring_id is null` (and perform bill-undo deletion inside a `SECURITY DEFINER` `undo_bill_paid`).

#### SEC-18 — `.env` Bundled Verbatim in APK Assets & Root `.gitignore` Missing `.env`
- **Status:** **Partly fixed.** Root `.gitignore:9-11` ignores `.env` / `*.env` (`!.env.example`), but `mobile/pubspec.yaml:77` still bundles `- .env` verbatim as an APK asset via `flutter_dotenv`.
- **Severity:** Düşük
- **Confidence:** Emin
- **Location:** `mobile/pubspec.yaml:74-77`, `.gitignore:1-6`
- **Attack path:** `mobile/.env` is packaged in plaintext inside `assets/flutter_assets/.env` of every compiled APK. Today it only holds public client values (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `BRANDFETCH_CLIENT_ID`), and `SupabaseConfig` rejects secret keys. However, if any real secret is ever added to `.env`, it will be shipped inside the APK. Also, root `.gitignore` does not ignore `.env` (only `mobile/.gitignore:51` does).
- **Why it works:** `flutter_dotenv` requires `.env` as a Flutter asset.
- **Suggested fix:** Add `.env` / `*.env` (with `!.env.example`) to root `.gitignore`, and consider switching to `--dart-define-from-file` so `.env` is not bundled as a raw asset.

#### SEC-19 — Unverified SMS Parser Fallback Regex Can Capture Preceding Text/PII into `merchant_raw`
- **Status:** **Partly fixed.** `cleanMerchant()` (`mobile/lib/features/bank/data/sms_parser.dart:281-300`) strips punctuated greetings (`_greetingWithSep`) and fixed phrases (`Sayın Müşterimiz`, `Sayın Kart Sahibi`), but still fails on unpunctuated name greetings like `"Sayin AD SOYAD MIGROS isyerinde 100 TL harcama"`.
- **Severity:** Düşük
- **Confidence:** Muhtemel
- **Location:** `mobile/lib/features/bank/data/sms_parser.dart:122-140, 284-294`
- **Attack path:** `cleanMerchant()` strips card masks and 4+ digit runs (`\d{4,}`), blocking OTPs, card numbers, and IBAN blocks. However, the unverified `_merchantFirst` fallback regex (`line 137`: `([^.!:,]+?) (?:uye )?isyerin(?:de|den)`) can capture preceding text without punctuation (e.g., `"Sayin AD SOYAD MIGROS isyerinde 100 TL harcama"`) into `merchant_raw`, which is stored in `bank_transactions` and shown in notifications.
- **Why it works:** The greedy-before-delimiter group has no start-of-merchant anchor for unverified bank formats.
- **Suggested fix:** Strip common greeting prefixes (e.g., `sayin ...`) in `cleanMerchant()` and tighten rules as additional banks are verified with real SMS samples.

#### SEC-20 — Edge Function Hardening (`scan-receipt` / `monthly-report`)
- **Status:** **Partly fixed.** Point 2 is fixed: the whole `scan-receipt` handler is in `try/catch`. Points 1, 3 and 4 are deferred (low impact).
- **Severity:** Düşük
- **Confidence:** Emin
- **Location:** `supabase/functions/scan-receipt/index.ts:27-32, 45-83`, `supabase/functions/scan-receipt/model.ts:48-64`, `supabase/functions/monthly-report/handler.ts:53-62`
- **Details:**
  1. **Extension-derived MIME type (`scan-receipt/index.ts:27-32, 68`):** `mimeType` is inferred from file extension rather than inspecting magic bytes of the downloaded `Uint8Array` (low risk since Deno does not decode the image locally; Gemini rejects invalid images).
  2. **Uncaught exceptions before `try` (`scan-receipt/index.ts:45-83`):** Errors in `getUser()`, `rpc()`, `storage.download()`, or `log()` inside `catch` are outside `try/catch`, unlike `monthly-report/handler.ts`.
  3. **Visual prompt injection (`scan-receipt/model.ts:48-64`):** A crafted image could coax Gemini to dump `RECEIPT_PROMPT` into `items[].name` (low impact — the prompt holds no secrets and Gemini has no tools or DB access).
  4. **Missing explicit JSON body cap & `Bearer ` prefix check:** Enforcing a small body size check and `/^Bearer\s+(\S+)$/i` before calling `getUser()` reduces unnecessary GoTrue calls when `verify_jwt = false`.
- **Suggested fix:** Wrap the entire `scan-receipt` handler in `try/catch`, check image magic bytes before calling Gemini, and validate `Bearer ` prefix locally.

#### SEC-21 — Database & Storage Defense-in-Depth Gaps
- **Status:** **Partly fixed.** Points 1–3 are fixed (`..` refused in paths, photo path frozen, scan log closed, `valid_reminder_times` revoked from `anon`). Point 1 was defense in depth, not a working attack. Point 4 (`join_group` rate limit) is deferred.
- **Severity:** Düşük
- **Confidence:** Emin
- **Location:** `supabase/migrations/0005_storage.sql:8-54`, `supabase/migrations/0010_receipt_scanning.sql:57-59`, `supabase/migrations/0015_bill_scanning.sql:51-53`, `supabase/migrations/0021_reminder_settings.sql:20-34`, `supabase/migrations/0003_functions_views.sql:130-164`
- **Details:**
  1. **Path `..` defense-in-depth:** `storage.objects` policies (`0005`), `bills.image_path` check (`0015:51-53`), and `save_receipt()` (`0023:281-283`) check the first folder segment but do not explicitly reject `..` (mitigated at the HTTP layer by Supabase Storage and by the strict UUID regex in `scan-receipt`). Direct `UPDATE` on `public.receipts` (`receipts: update own`) also lacks an `image_path` folder check.
  2. **`receipt_scans` telemetry poisoning (`0010:57-59`):** Authenticated users can directly `INSERT` fabricated `receipt_scans` rows (they cannot delete/update rows, so they cannot lower their daily count, only inflate telemetry).
  3. **`valid_reminder_times` grant (`0021:20-34`):** Pure `IMMUTABLE` helper missing `REVOKE EXECUTE ... FROM public, anon`.
  4. **`join_group` rate limiting (`0003:130-164`):** 6-char 32-symbol invite codes ($2^{30} \approx 1.07 \times 10^9$ combinations) have no DB-level failed-attempt throttling.
- **Suggested fix:** Add `not like '%..%'` checks on `image_path` and freeze `receipts.image_path` on update; move `receipt_scans` inserts into a `claim_receipt_scan()` RPC (also fixes SEC-05); revoke `anon`/`public` execute on `valid_reminder_times`.

#### SEC-22 — Third-Party Metadata Disclosure (Brandfetch & Google Fonts)
- **Status:** **Deferred.** Privacy notice.
- **Severity:** Düşük
- **Confidence:** Emin
- **Location:** `mobile/lib/core/widgets/merchant_logo.dart:33-42`, `mobile/lib/core/utils/merchant_domains.dart:10-29`, `mobile/pubspec.yaml:39`
- **Details:** Brandfetch requests are strictly allowlisted to 15 major Turkish chains (unknown merchants are never sent), but because logos are fetched directly via `Image.network` from `cdn.brandfetch.io` on every cold start (memory-cached only), Brandfetch observes the user's IP address and which of those 15 chains appear in their expense history. `google_fonts` similarly fetches fonts from `fonts.gstatic.com` at runtime.
- **Suggested fix:** Document in privacy notice, or bundle fonts/logos statically if zero third-party metadata leakage is required.

---

## Checked and OK

- **RLS coverage:** RLS is enabled on every table across `0001–0025`, and all policies are scoped `TO authenticated` (no `anon` table access).
- **Views (`security_invoker`):** Both `public.group_balances` (`0003`, `0022`, `0024`) and `public.monthly_category_totals` (`0003`, `0013`, `0019`, `0020`, `0024`) use `with (security_invoker = true)` and revoke `anon` access.
- **`SECURITY DEFINER` hygiene:** Every `SECURITY DEFINER` function across `0001–0025` sets `SET search_path = ''`, uses schema-qualified object names, checks `auth.uid()`, and revokes `EXECUTE` from `public, anon`. Trigger/internal helpers (`handle_new_user`, `set_updated_at`, `generate_invite_code`, `guard_*`, `has_pending_approvals`) are also revoked from `authenticated`.
- **Approval core enforcement (`0024`, `0025`):** `respond_approval()` strictly enforces `auth.uid()` (payer-only for expense approval, own-share-only for share approval, non-creator party-only for ledger approval); `resubmit_expense()` requires `created_by = auth.uid()` and `'rejected'` → `'pending'` only; `set_line_paid()` requires `creditor_id = auth.uid()` and `approval = 'approved'`; `guard_expense_update()` blocks `authenticated` from modifying `approval`, `reject_reason`, or `approval_at`.
- **Custom split math (`0019`, `0023`):** `add_group_expense_shares()` validates positive amounts, rejects negative/fractional/non-numeric shares and non-members/former members, and verifies `sum(shares) = p_amount_kurus`.
- **`profiles` privacy:** Owner-only RLS (`0004:53-60`); `group_member_profiles()` exposes only `group_id, user_id, display_name, role, left_at` for co-members — `monthly_income_kurus` is never leaked.
- **Notifications (`0025`):** `my_notifications()` is `SECURITY INVOKER`, scopes all queries to `auth.uid()` and current groups, and prevents reading other users' notifications or forging approval/paid events.
- **Custom categories & budgets (`0020`):** Built-in categories cannot be modified (`key is null`); `save_category`, `delete_category`, and `save_budget` enforce ownership and visibility; `budgets`/`budget_categories` RLS and composite FK `(budget_id, user_id)` prevent cross-user tampering.
- **Edge Function authentication & error handling:** Both `scan-receipt` and `monthly-report` use `SUPABASE_ANON_KEY` (zero service-role key usage), verify the caller via `supabase.auth.getUser(token)`, enforce RLS on every DB/Storage call, never log or return `GEMINI_API_KEY` or stack traces, and set no permissive CORS headers.
- **`monthly-report` privacy & prompt injection (`monthly-report/report.ts`, `db.ts`):** Zero free-text user data (no merchant, item, group, person, note, or custom category name) is sent to Gemini — only whole-lira numbers, percentages, month labels, and 10 hardcoded category names. Output numbers are grounded against `allowedNumbers`.
- **Storage bucket (`0005_storage.sql`):** `receipts` bucket is private (`public = false`), capped at 5 MB, restricted to JPEG/PNG/WebP, and isolated per `{auth.uid()}/` folder; app fetches photos via 5-minute signed URLs.
- **Repo secrets & startup key guard:** Neither `mobile/.env` nor `supabase/.temp` is tracked in git or git history. No hardcoded secrets exist in `mobile/lib`. `SupabaseConfig.fromEnv` explicitly refuses `sb_secret_*` and `service_role` JWTs.
- **Android manifest & IPC:** Static `BankSmsReceiver` requires `android.permission.BROADCAST_SMS`; `nosms` flavor cleanly strips SMS permissions and receiver; `RECORD_AUDIO` is removed; cleartext traffic is disabled by default; `ScheduledNotificationReceiver` / `ScheduledNotificationBootReceiver` are `exported="false"`; no custom URL deep links exist; `SharedPreferences` in Kotlin stores only boolean flags (never raw SMS); `debugLog` is gated behind `kDebugMode`; notification payload routing (`routeForPayload`) uses a strict 3-value allowlist behind the auth router guard.
- **Dependencies (`mobile/pubspec.lock`, `supabase/functions/*/deno.lock`):** Direct Flutter packages (`flutter_riverpod 3.5.0`, `go_router 18.1.4`, `supabase_flutter 2.18.3`, etc.) and Deno packages (`@google/genai@3.6.1`, `@supabase/supabase-js@2.119.2`, pinned with v5 lockfile hashes) are current with no known high-severity CVEs or unpinned remote imports.
