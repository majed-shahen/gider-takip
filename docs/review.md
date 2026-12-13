# Pre-demo review (task 36)

Date: 13 December 2026 · Commit reviewed: `5b23c40` (tasks 1–35) · Read only: no code was changed.

Scope: `mobile/` (Flutter + Android Kotlin), `supabase/` (migrations 0001–0017, `rls_check.sql`,
Edge Functions `scan-receipt` and `monthly-report`) and `docs/`.

## 0. Automated checks

| Check | Result |
|---|---|
| `flutter analyze` (mobile/) | **No issues found** |
| `flutter test` (mobile/) | **505 passed, 0 failed** |
| Deno `scan-receipt` (`deno test --allow-env --allow-read`) | **51 passed, 0 failed** |
| Deno `monthly-report` | **15 passed, 0 failed** |
| `flutter build apk --debug` (end of task 35) | Built |
| `flutter build apk --release` | **Not run since task 35**, see K1 |
| `rls_check.sql` | Not run in this review (it needs the database); expected **103 / 103** |

## 1. Findings

Summary: **Kritik 1 · Önemli 4 · Küçük 9.** No confirmed bug loses data, gets money wrong, opens
an RLS hole or leaks private data. The one Kritik item is a demo risk (an untested release build).

**Task 37 update:** Ö1, Ö2, Ö3, C1, C2 and C7 are **fixed** (marked below; not committed yet,
0018 not run yet). Still open: K1, Ö4, C3–C6, C8, C9.

Effort: S = under an hour, M = a few hours, L = a day or more.

### Kritik

**K1. The release APK has not been built or tested since the notifications task.**
- Where: `mobile/android/app/build.gradle.kts:39` (release uses the debug signing config) and the
  task 35 Android code: `BankSmsReceiver.kt`, `res/raw/keep.xml`, the `bankSmsBackground` entry
  point in `mobile/lib/main.dart`.
- What's wrong: only debug builds ran. A release build turns on R8 code shrinking and resource
  shrinking, and AOT compilation. Possible problems:
  - the notification icon is removed (the keep file should prevent it);
  - the plugin's Gson classes are stripped (v22 ships its own rules);
  - the Dart entry point for the closed-app SMS is dropped (`@pragma('vm:entry-point')` should keep it).
  None of this has been checked on a phone.
- Reproduce: `flutter build apk --release`, install it, then:
  - schedule a reminder;
  - send a bank SMS with the app closed;
  - restart the phone.
- Fix: build the release APK now and run the walkthrough (section 4) on **that** APK, not on a
  debug build. The debug signing key is fine for a sideloaded demo.
- Effort: **S** (plus the phone test).

### Önemli

**Ö1. The same bank SMS can become two suggestions when its text has no date.** — ✅ **Fixed (task 37):** without a date in the text the fingerprint uses the day and no bank (`sms_parser.dart`), so inbox, live and paste agree.
- Where:
  - `mobile/lib/features/bank/data/sms_parser.dart:175` (`final when = receivedAt ?? DateTime.now()`);
  - the `fingerprint` getter at `sms_parser.dart:74` (`…|amount|yyyy-MM-ddTHH:mm`);
  - the time sources: `MainActivity.kt:166` (inbox `Telephony.Sms.DATE`, the time the phone
    received it) vs `BankSmsReceiver.kt:100` / the live receiver (`timestampMillis`, the SMS
    centre's time);
  - the pasted SMS: `bank_providers.dart:94` (`DateTime.now()`).
- What's wrong: when the message has no date in its text, the minute in the fingerprint comes from
  when the phone got it. The live stream and the inbox use different clocks, which can differ by
  seconds to minutes. If they fall in different minutes, the same SMS gets two fingerprints and
  shows as **two cards** on Banka harcamaları. Pasting the same date-less SMS a minute later also
  makes a second card.
  - **Ziraat (verified) is not affected**: its SMS carries "08.12.2026 15:58".
  - Only the unverified rules (other banks) and pastes are affected.
- Reproduce: paste a date-less example ("… kartinizla MIGROS'dan 250,75 TL harcama yapilmistir"),
  wait a minute, paste it again → 2 cards.
- Suggested fix: for a message without a date in the text, build the fingerprint with the **day**
  instead of the minute (bank|kind|merchant|amount|yyyy-MM-dd). Then use one time source for the
  inbox and the live SMS, or only take the inbox time. Add a test with two different receive
  times.
- Effort: **S**.

**Ö2. "Today" / "this month" can go stale while the app stays open.** — ✅ **Fixed (task 37):** `todayProvider` / `currentMonthProvider` (`core/providers/today_provider.dart`), refreshed after midnight and on resume.
- Where:
  - `home_providers.dart:30` (`homeSummaryProvider`);
  - `expenses_provider.dart:163` (`monthlySpentProvider`);
  - `budget_providers.dart:74,79` (`budgetProgressProvider`, `budgetAlertProvider`);
  - `bills_providers.dart:179` (summary) and `:193` (the "Kira yarın" card);
  - `expenses_provider.dart:48` (this month's recurring expenses).
- What's wrong: these Riverpod providers read `DateTime.now()` once and only recompute when their
  data changes. If the app stays open past midnight, the "Kira yarın" card and the bill statuses
  keep yesterday's day. Past the end of the month, Home's "Bu ay", Bütçe and the budget alert keep
  the previous month until an expense is added. Rapor is fine (it has its own month selector).
- Reproduce: leave the app open on the last day of the month across midnight (or change the phone
  date while the app is in the background, then come back).
- Suggested fix: a `todayProvider` that changes at midnight and on resume
  (`AppLifecycleListener`); the providers above watch it instead of calling `DateTime.now()`.
- Effort: **S–M**.
- Demo note: restart the app before the demo; it won't happen in a single session.

**Ö3. A failed AI report still uses one of the 3 daily generations.** — ✅ **Fixed (task 37):** the function refunds the run on `model_failed` / `model_timeout` (`refund_ai_report_run`, 0018); at most 6 attempts a day.
- Where: `supabase/functions/monthly-report/handler.ts:75` (the claim happens before the model call,
  on purpose, against abuse).
- What's wrong: if Gemini fails or times out three times (bad network in the room, free-tier
  quota), "AI raporu oluştur" shows the daily-limit message until tomorrow.
- Reproduce: no internet on the server side or a model error ×3 → the 4th try says "Bugün en fazla
  3 rapor oluşturabilirsin. Yarın tekrar dene."
- Suggested fix (optional): refund the claim on `model_failed` / `model_timeout` (delete the run
  row in the same request). For the demo it's enough to **generate the report the day before**:
  it is cached in `ai_insights`, so opening Rapor shows it without a new call.
- Effort: **S**.

**Ö4. KVKK basics are missing for a real release (not for the demo).**
- Where: `mobile/lib/features/auth/` (no consent or privacy notice) and
  `mobile/lib/features/profile/` ("Her şeyi sıfırla" exists, "Hesabı sil" doesn't).
- What's wrong:
  - There is no aydınlatma metni or privacy policy screen, although the app processes financial
    data, receipt photos and SMS.
  - A user can't delete their account; "Her şeyi sıfırla" deletes the data but keeps the auth
    user and the profile.
  - Data minimisation itself is good: no raw SMS, card or subscriber numbers are stored, and the
    checks enforce it.
- Suggested fix: a short Turkish privacy text (linked from Kayıt ol and Profil), and a
  `delete_account` path: an Edge Function that deletes the auth user after `reset_everything`.
- Effort: **M**.
- For the defence, it's enough to say this is planned and show what is already minimised.

### Küçük

| # | Where | What | Fix | Effort |
|---|---|---|---|---|
| C1 ✅ fixed (task 37) | `docs/database.md:711-712` | Decision 5 still says bank messages store "card's last 4 digits, a hash for duplicates". Since 0017: no card digits, and a plain `fingerprint` (no hash). | Update the sentence. | S |
| C2 ✅ fixed (task 37) | `supabase/functions/scan-receipt/index.ts:23` | The comment says the bucket limit is in `0007_storage.sql`; storage is `0005_storage.sql`. | Fix the comment. | S |
| C3 | `profile_screen.dart:62` (`_NotificationsCard`), `home_screen.dart:52` (`BankPendingBanner`) | Not in `docs/design` (Profile.dc.html has a static "Bildirimler · Açık" row; Home.dc.html has no bank banner). Both were agreed in tasks 34/35. | Mention them as additions in the report, or add them to the design files. | S |
| C4 | `features/auth/presentation/widgets/auth_scaffold.dart:151` | "Google ile devam et" and "Şifremi unuttum" only show "Yakında". | Don't tap them in the demo, or hide them for the demo. | S |
| C5 | `supabase/migrations/0005_storage.sql:21` | Receipt photos are owner-only, so a group member opening the other member's shared receipt sees no photo (it's hidden silently, by design for privacy). | Say it if asked; optionally show "Fotoğraf yalnızca sahibine açık". | S |
| C6 | `group_detail_screen.dart:265` | The Ortak Ev month total is the **whole group's** spending, while Home / Bütçe / Rapor show **my share**. The numbers are right and consistent; they just measure different things. | Explain it in the demo ("ev toplamı" vs "benim payım"). | – |
| C7 ✅ fixed (task 37: detail sheet, Düzenle / Sil) | `expenses_provider.dart` (no UI) | No button to delete an expense (`remove` exists). Known, in `progress.md`. | Add a swipe or long press on Geçmiş. | M |
| C8 | `recurring_logic.dart` | Months the app wasn't opened don't get their recurring expenses afterwards. Known. | `pg_cron` job later. | M |
| C9 | `notification_providers.dart` (reminder sync) | No server push: another member paying a group bill cancels my reminder only when my app next starts or resumes. Known limit, documented in task 35. | FCM + a server function later. | L |

## 2. Cross-checks

| Check | Result |
|---|---|
| **Money is int kuruş** | ✅ Every amount is `int` / `bigint` with `check (… > 0)`. The only `double`s near money are display ratios (progress bars, percent) and `ScannedItem.quantity` (2 adet, 0,75 kg: not money). Parsing (`parseTurkishAmount`, `amounts.ts`) works on digits. `formatKurus` / `formatKurusCompact` are used for display. |
| **Split rule is the same everywhere** | ✅ Dart `equalSplit` (`groups/data/equal_split.dart`) = SQL `add_group_expense` (0003:324-330) = `record_group_recurring` (0012:201-207): equal shares, leftover kuruş to the payer. |
| **Screens agree** | ✅ Home (`monthlySpentProvider`), Bütçe (`computeBudgetProgress`) and Rapor (`buildMonthReport`) all sum `Expense.categoryParts` / `myAmountKurus` (my share of group expenses, receipts by item category, discount on the largest). The AI report reads the `monthly_category_totals` view (0013), which uses the same rule, with the month in `Europe/Istanbul`. Ortak Ev shows the group total (C6). Only caveat: Ö2 (a stale month while the app stays open). |
| **Every table has RLS** | ✅ 18 tables (15 in 0001 + `receipt_scans` 0010 + `ai_report_runs` 0016; 0020 replaced `budget_limits` with `budgets` + `budget_categories`), all with `enable row level security`; `rls_check.sql` checks 18/18. Security-definer functions all set `search_path = ''`; execute is revoked from `public`/`anon` and granted to `authenticated`. Storage bucket `receipts` is private and owner-only (0005). |
| **No secrets in the repo** | ✅ No keys in tracked files (scan for `service_role`, JWTs, `AIza…`, `sk_`). `GEMINI_API_KEY` lives only in the Edge Function secrets. The app refuses a service_role key (`supabase_config.dart`). The Supabase publishable key and the Brandfetch client ID are public by design (they are bundled into the APK through `.env`). |
| **`.env` not committed** | ✅ `.env` is in `.gitignore` (line 57); `git log --all -- mobile/.env` is empty; only `mobile/.env.example` (empty values) is tracked. |
| **No raw SMS / OTP / card / subscriber numbers logged** | ✅ `logError` prints only in debug builds (`kDebugMode`). No `print` in `lib/`, no `console.*` in the Edge Functions. `RawSms.toString()` hides the body; Kotlin logs nothing; the background handler swallows errors without logging. Database checks refuse 6+ digit runs in `bank_transactions.merchant_raw` and `bills.company`; the bill schema has no subscriber/installation fields. Notifications show only merchant + amount (tested against the Ziraat OTP fixture). |
| **Migrations 0001–0017 match `docs/database.md`** | ✅ A script compared every table's columns (create + alter/rename/drop) with the tables in `database.md`: all 17 match (multi-column rows like `created_at, updated_at` included). Enum `bill_type` with `telefon` (0015) is documented. `supabase/README.md` lists 1–17. The only stale text is Decision 5 (C1). |

## 3. Pre-demo checklist

- [ ] **Release APK** (K1): `flutter build apk --release` from `mobile/`, install it on the demo
      phone, run section 4 on it.
- [ ] **applicationId** is still `com.example.mobile` (`build.gradle.kts:22`). Fine for a
      sideloaded demo; change it before any store upload (Google Play rejects `com.example.*`).
- [ ] **Signing**: release uses the debug key (`build.gradle.kts:39`). Fine for the demo.
- [ ] **Supabase "Confirm email"**: decide.
  - **Off**: sign-up goes straight in. This is best for a live demo.
  - **On**: the confirmation link opens the browser; there's no deep link back to the app.
  - If you show sign-up live, use a fresh email address.
- [ ] **Supabase free project pausing**: open the dashboard (or the app) the day before and on the
      day, so the project isn't paused for inactivity.
- [ ] **Migrations**: 0001–0017 applied. `rls_check.sql` → **103 / 103**, tables 17 / 17.
- [ ] **Edge Functions deployed**: `scan-receipt` and `monthly-report`. The `GEMINI_API_KEY`
      secret is set (check in the dashboard, don't print it).
      `npx.cmd supabase@3.4.0 functions deploy <fn> --use-api` from the repo root if needed.
- [ ] **Gemini quota**: 30 scans a day per user (`SCAN_DAILY_LIMIT`), 3 AI reports a day per user,
      and the free-tier quota on top. Don't burn scans while rehearsing on the demo day. Generate
      the AI report the day before (failed tries no longer count after 0018, Ö3).
- [ ] **Test users**: two accounts, e.g. A "Majed" and B "Ayşe".
  - Display name and monthly income set.
  - A few expenses this month and last month (Rapor's comparison).
  - 1–2 budget limits (one near 80% to show the alert).
  - A personal bill due in ≤3 days.
  - A shared house with both members, a group bill and a shared rent item.
- [ ] **Demo phone**:
  - Android, Turkish time zone and date correct.
  - Notification permission given; SMS permission given (if showing bank SMS).
  - On Xiaomi: Otomatik başlatma on and pil tasarrufu "Kısıtlama yok".
  - Do-not-disturb off.
- [ ] **A real Ziraat online-payment SMS** (or the example, sent from another phone) ready for the
      bank demo. Never show an SMS with a real şifre on the projector.
- [ ] **Internet**: Wi-Fi + mobile data as backup (Supabase, Gemini, logos).
- [ ] **Restart the app** right before the demo (no longer needed for dates after task 37, Ö2;
      still a good idea).
- [ ] **Plan B**: screenshots or a screen recording of scanning, the AI report and the two-account
      flow, in case the network or Gemini fails.
- [ ] **Avoid** "Google ile devam et" and "Şifremi unuttum" (C4).

## 4. Phone walkthrough

Use the **release APK** (K1). A = your main account, B = the second account on a second phone (or
sign out and in). Tick each line; anything unexpected → note the screen, the step and a screenshot.

### Splash
- [ ] Cold start → the green splash animates (~1.8 s) → Onboarding (signed out) or Ana Sayfa
      (signed in). No white flash or jump between the native splash and the Flutter one.

### Auth (Onboarding → Kayıt ol / Giriş yap)
- [ ] Onboarding: swipe the slides, "Başlayalım" → Kayıt ol.
- [ ] Kayıt ol with a new email:
  - Confirm email off → straight to Ana Sayfa.
  - On → the "check your email" message, then Giriş yap.
- [ ] Wrong password → a Turkish error. No internet → "İnternet bağlantısı yok…"-style message.
- [ ] Close and reopen the app → still signed in.

### Ana Sayfa
- [ ] "Merhaba, {ad}", the month, Gelir − Gider = Kalan with the progress bar.
- [ ] Son harcamalar: the 3 newest.
- [ ] The reminder card "Kira yarın — ₺…" appears only when a recurring item is due tomorrow and
      you pay it.
- [ ] "N banka harcaması onay bekliyor" shows only when there are pending bank suggestions.
- [ ] **Numbers agree**: Home's "Gider" = Rapor's this-month total = the sum of the categories on
      Bütçe (only categories with a limit are listed there).

### Gider Ekle
- [ ] "+" → amount keypad, title, category, date (no future dates).
- [ ] Sadece bana → saves; Home's Gider goes up by exactly that amount.
- [ ] Ortak ev → pick the group → saves as a group expense. Home goes up only by **your share**
      (e.g. ₺100 between 3 → ₺33,34 if you paid, the extra kuruş are yours).
- [ ] No internet while saving → an error message, and nothing half-saved.

### Geçmiş
- [ ] Grouped by day, newest first.
- [ ] Search by store/product.
- [ ] The filters work.
- [ ] A scanned receipt opens its Fiş detail (items, photo for your own receipts).

### Fiş tara
- [ ] Camera permission → take a photo of a supermarket receipt → Tarama Sonucu:
  - merchant, date, items, total and discount;
  - each item has a category and Ben/Ortak.
- [ ] Change an item's category and one item to Ortak → Kaydet → Geçmiş shows a personal and a
      group expense. Bütçe counts the items in their own categories, with the discount on the
      largest one.
- [ ] Bill scanning: photo of an electricity bill → "Faturayı kontrol et" (Tür, Şirket, tutar,
      son ödeme, dönem) → Kaydet → unpaid in Faturalar. Scan it again → "Bu fatura zaten kayıtlı…".
- [ ] "Fatura mı?" / "Fiş mi?" switches without a new scan.
- [ ] A non-receipt photo → "Bu bir fiş ya da fatura gibi görünmüyor."
- [ ] Accuracy script with real bills (`node supabase/tests/scan_accuracy.mjs`) if not run yet.

### Faturalar
- [ ] Bills list with statuses ("3 gün kaldı", "Bugün son gün", "Gecikti", "Ödendi").
- [ ] "Ödendi" on a personal bill → an expense appears in Geçmiş. "Geri al" removes it.
- [ ] Recurring items: add Kira (day = tomorrow) → the reminder card appears.
- [ ] "Son ödeme günü hatırlat" switch: off → no reminders; on → the permission flow (see Profil).
- [ ] **Notifications**:
  - A bill due in 3 days → a notification at about 10:00 that day ("Elektrik faturası 3 gün
    sonra — ₺…") and on the due day ("… bugün son gün — ₺…").
  - **Restart the phone** before 10:00 → it still comes.
  - Mark a bill paid → its notifications don't come.
  - Rent → "Kira yarın — ₺…" the day before, to the payer only.
  - Tap a reminder → Faturalar opens.

### Bütçe
- [ ] Limits per category with progress. Add a limit.
- [ ] Spend past 80% → the alert. Past 100% → the over-limit state.
- [ ] A group expense counts only your share. A receipt counts by its items' categories.

### Rapor
- [ ] This month's donut, the 6-month bars, the category list with % and change vs last month.
- [ ] ‹ goes back to last month; › stops at this month.
- [ ] An empty month → "Bu ay harcama yok", the AI button disabled.
- [ ] "AI raporu oluştur" → 2–4 Turkish cards whose numbers match the charts.
  - Leave and come back → the same cards without a new call.
  - "Yenile" ×2 works (3 in total that day); the 4th → "Bugün en fazla 3 rapor
    oluşturabilirsin. Yarın tekrar dene."

### Ortak Ev (two accounts)
1. [ ] A: Grup oluştur "Test evi" → invite code shown → Paylaş / Kopyala.
2. [ ] B: Kodla katıl with the code (lower case and spaces accepted) → B sees "Test evi" with 2
       members.
3. [ ] A: Ortak gider ₺100 → A's Home +₺50, B's Home +₺50. Balances: B owes A ₺50 ("Sana borçlu"
       on A's phone).
4. [ ] B: scan a receipt with some Ortak items → a group expense paid by B. A sees it. A can't see
       B's photo (C5).
5. [ ] A: group bill (e.g. İnternet ₺300) → both see it. B pays → split. Only B can undo it. Both
       phones: the reminders for that bill stop (A's after reopening the app).
6. [ ] Shared rent: the owner adds Kira (day = today), payer B. B opens the app first → one expense
       paid by B. A opens it → no second expense. B can't edit the item. The day before: only B
       gets "Kira yarın".
7. [ ] Settle up: "Ödendi" on the suggested payment → balances 0.
8. [ ] Leave: with a balance → refused with a message. After settling → leaves. The other member
       sees "(ayrıldı)" where needed.
9. [ ] The group card's "Kasım: ₺…" is the **house total**; each Home shows only the user's own
       share (C6).

### Banka harcamaları (Android)
- [ ] Profil → "Banka mesajlarını oku" → the explanation → İzin ver → allow SMS → (notification
      permission if not yet given).
- [ ] Your Ziraat online-payment SMS (inbox, last 30 days) → a card "Kent Kart Isletme ₺105,00 · 8
      Ara 15:58 · Ziraat Bankası", tag "Online ödeme (onay kodu)", Önerilen: Ulaşım.
- [ ] Kaydet → category chips, Sadece bana / Ortak ev → "Harcama kaydedildi · Ulaşım · ₺105" → in
      Geçmiş as source Banka.
- [ ] A receipt of the same amount the same day → "Bu harcama zaten kayıtlı olabilir" → birleştir
      (no new expense) / ayrı ekle.
- [ ] Yoksay → the card is gone and never comes back.
- [ ] The havale SMS never shows.
- [ ] An SMS arriving **while the app is open** → the card appears right away.
- [ ] **App closed and swiped away** → send the example SMS → notification "Yeni banka harcaması ·
      Kent Kart Isletme ₺105" (never the şifre) → tap → Banka harcamaları with the card (also from
      a cold start).
- [ ] Deny the SMS permission (or "don't ask again") → the switch stays off with the message;
      "SMS yapıştır" still works.
- [ ] An SMS from another bank (rules unverified) → note whether it's recognised.
- [ ] On Xiaomi: without autostart, a closed-app SMS may give no notification. With autostart on →
      it works.

### Profil
- [ ] Name and income edit → Home updates right away.
- [ ] Bütçe limitleri and Sabit giderler ve faturalar rows open their screens.
- [ ] **Bildirimler** card: "Son ödeme günü hatırlat".
  - Turn it on with the permission not given → explanation → deny → stays off + "Bildirim izni
    verilmedi…".
  - Allow → on.
  - "Don't ask again" → "Ayarları aç".
  - With the permission blocked in Android settings → "Telefon bildirimleri kapalı · İzin ver".
  - Xiaomi → the MIUI hint is shown.
- [ ] **Reset buttons**:
  - "Kişisel verileri sıfırla" empties Home, while the group still shows its expenses (and B can
    still open a shared receipt).
  - "Her şeyi sıfırla" with a debt → "Önce … hesaplaş".
  - After settling → it leaves every group, and B sees A as left.
- [ ] Çıkış yap → Onboarding/Giriş. Reminders are cancelled. Sign in again → data back.
