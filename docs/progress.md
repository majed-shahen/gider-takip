# Progress

Last updated: 26 December 2026

## Done (tasks 1–51)

All screens follow `docs/design/`. Money is stored as integer kuruş everywhere.
`flutter analyze` reports no issues and all 625 tests pass (offline, with fake backends).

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
| 11 | Real authentication (Supabase step 1) | `eb44331` | Packages: `supabase_flutter`, `flutter_dotenv`. URL + publishable key from gitignored `mobile/.env` (`.env.example` committed); `SupabaseConfig` refuses a secret/service_role key. `AuthRepository` (Supabase / fake for tests) behind `authProvider`: sign up with `display_name` metadata (the 0002 trigger fills `profiles`), sign in, sign out, auth events drive the router guard, the session survives restarts. Supabase errors → `AuthFailureKind` → Turkish messages (wrong password, email used, weak password, no internet, email not confirmed, too many tries). With "Confirm email" on, Register says so and opens Giriş. Name and monthly income are read from and saved to `public.profiles` (`profileProvider`); the sheets close only after saving and show an error otherwise. Release builds got the `INTERNET` permission. |
| 12 | Bottom sheets above the navigation bar | `273094b` | Fix: on Android with 3-button navigation the last button of every sheet was behind the nav bar (the app is edge-to-edge and `useSafeArea` only protects the top). New shared `showAppBottomSheet` (`core/widgets/app_bottom_sheet.dart`) lifts the content by the keyboard or the nav bar, whichever is taller; all 5 sheets use it. Widget test with a bottom view padding, plus a control test that shows the old behaviour. |
| 13 | Expenses, bills, rent on Supabase (step 2) | `561253e` | `ExpenseRepository` and `BillsRepository` (Supabase + in-memory fakes for tests); `expensesProvider`, `billsProvider`, `recurringExpensesProvider` are `AsyncNotifier`s that load the user's personal rows and save before changing the list. Categories mapped by `key` (`CategoryLookup`; unknown key → new `ExpenseCategory.diger`). Migration 0009: `mark_bill_paid` / `undo_bill_paid` (bill + expense in one transaction). Rent: this month's missing expense inserted with upsert-ignore-duplicates on `unique (recurring_id, recurring_month)`. Sample seeds removed from the app (now test data only); new users start empty with "Henüz harcama yok" on Home/History. Shared `AsyncStateView`: loader on first load, Turkish error + "Tekrar dene"; no automatic retries. Saves show errors inline (never a SnackBar over the button). "Ortak ev" disabled with a hint until groups exist (`OwnerToggle`). `logError` prints the original error in debug builds only (repositories, auth, profile). |
| 14 | Amount field like bank transfers | `cd3cf1b` | `AmountInputCard` (Gider Ekle, income, bill/rent sheet, budget limit) has a lira zone and a kuruş zone: digits build the lira part (5 → ₺5,00, 5000 → ₺5.000,00); tapping ",00" or the comma/dot key moves to kuruş (",2" + grey "0" = 20 kuruş, then ",25"); tapping the lira part goes back; Backspace deletes in the active zone and, with no kuruş left, returns to lira. No leading zeros, max ₺10.000.000. Rules in the pure `AmountEntry` (`core/utils/amount_entry.dart`, unit-tested); keystrokes come from a hidden field with a sentinel character (so Backspace works on "empty"). Active zone in primary with a blinking caret, untouched parts grey, primary 2px border while focused, no selection or handles, decimal numeric keyboard. A pre-filled value (e.g. income ₺22.000) is edited by deleting first, like bank apps. `KurusInputFormatter` removed. |
| 15 | Budget limits and switches on Supabase (step 3) | `27baf04` | `BudgetRepository` (Supabase + fake): `budgetLimitsProvider` is an `AsyncNotifier` on `public.budget_limits` (oldest first; edit = upsert on the primary key, so the card keeps its place). New users have no limits: Bütçe shows "Henüz limit yok", Profil "Henüz yok". Bütçe has the loader / error + "Tekrar dene" (`AsyncStateView` over limits and expenses). The limit sheet closes only after saving and shows errors above "Kaydet". Gider Ekle waits for the limits before checking 80 % / over, so a category that was already over isn't reported again. "Banka mesajlarını oku" and "Son ödeme günü hatırlat" are saved in `profiles` (derived from `profileProvider`); shared `SavedSwitch` flips only after saving, SnackBar on failure. Shared `EmptyState` (Home, History, Budget). Sample limits are test data only. No migration needed. |
| 16 | Receipt scanning, parts 1–2 of 7: logic + database | — (not committed) | **Logic** (`features/scan/data/`, pure, unit-tested): `ScannedReceipt` / `ScannedItem` parse the `scan-receipt` Edge Function's answer (status ok / unreadable / not_receipt, merchant, badge, date, items with raw + readable name, kuruş, category key, warnings) and reject anything outside the contract (`FormatException`; money must already be kuruş integers). `checkReceipt` + `receiptMismatchMessage`: sum(items) − discount vs. printed total. `allocateDiscount` (largest remainder, exact to the kuruş) and `splitReceipt` (Ben / Ortak parts, ₺0 part skipped, category = most expensive item). `receiptItemRows` (the `save_receipt` payload) and `normalizeItemName` ("ŞAMPUAN" → "sampuan"). `newUuidV4()` (`core/utils/uuid.dart`, `Random.secure`). `ExpenseCategory.sebzeMeyve` added (seeded since 0006). **Database** `0010_receipt_scanning.sql`: `receipts.discount_kurus`; `receipt_scans` log (owner reads/inserts, never updates or deletes); `receipt_scans_today()`; `save_receipt` (receipt + items + personal expense in one transaction, retry-safe, "Ortak" refused until groups exist). `rls_check.sql`: 7 new checks (45 in total). |
| 17 | Receipt scanning, part 3 of 7: `scan-receipt` Edge Function | `844b06f` | `supabase/functions/scan-receipt/`: checks the caller's token in code (no service-role key, RLS applies), the image path (own folder), the daily limit (`receipt_scans_today`, default 30); downloads the photo as the user; asks Gemini 3.5 Flash-Lite with a JSON schema and a prompt for Turkish receipts (abbreviations → readable names, raw text kept, tax/total/payment lines skipped, weight lines, item vs. receipt discounts); logs one `receipt_scans` row per attempt. The model returns amounts as printed; `parseTurkishAmount` turns them into kuruş, and `receipt.ts` builds the app contract (price_missing, quantity_mismatch, date_missing, total_missing; dates in Turkey time; badge fallback). Deno tests: 33 passing. `supabase/tests/scan_accuracy.mjs`: real-function accuracy run over the gitignored `receipt-photos/` folder. Root `.gitignore`, minimal `supabase/config.toml`. Deployed 11 Dec 2026, redeployed with the fixes from accuracy run 1 (runs below). |
| 18 | Receipt scanning, part 4: data layer + Fiş tara screen | — (not committed) | **Data** (`features/scan/data/`): `ReceiptRepository` (Supabase + fake): `uploadPhoto` to `receipts/{uid}/{uuid}.ext`, `scan` (calls `scan-receipt`; the function's `{error}` codes → `ScanError`), `deletePhoto` (never throws), `save` (`save_receipt` RPC with `receiptItemRows`; used from part 6). `scan_photo.dart`: jpg/png/webp only, 5 MB. Turkish messages in `scan_error.dart`. **State** (`scan_providers.dart`, autoDispose): `ScanController` → Idle / Reading / Found / Rejected (unreadable, not a receipt) / Failed (with or without "Tekrar dene"). Checks format and size before uploading; a second photo while reading is ignored; a scan that ends after sign-out or after the screen closed is dropped and its photo deleted; back from Tarama Sonucu without saving deletes the photo. **Screen** (`scan_screen.dart`, Scan.dc.html): live back camera (`camera` 0.12.2, ~1080p JPEG, no audio), torch button, "Galeriden seç" (`image_picker` 1.2.4, scaled to max 2000×3000), green frame with a scan line that moves while reading; permission denied / no camera / camera error states with the gallery still usable; error banner with "Tekrar dene", "Tamam" or "Elle gir" (daily limit → Gider ekle). Camera released in the background and reopened on return. While a photo is read (or reviewed) it stays in the frame as a dimmed still image with a spinner and "Fiş okunuyor…", and the camera stays off; it restarts only when the scan is back to idle / rejected / failed (phone bug fix: returning from the system gallery reopened the live camera during the scan). Scan colors added to `AppColors` and design-system.md. `RECORD_AUDIO` removed from the merged manifest. Tests: 27 new (225 in total). |
| 19 | Receipt scanning, part 6: Tarama Sonucu ("Fişi kontrol et") | — (not committed) | **Logic** `ReceiptDraft` (pure, unit-tested): the receipt under review; edits (item edit / delete / add, merchant with its badge, date) set `edited`; live mismatch check (`checkReceipt`), Ben/Ortak split (`splitReceipt`), `blockReason` (no items, an item still at ₺0, empty merchant). A total mismatch only warns, so an untouched correct scan saves with **one tap**. **Saving** `ScanController.save`: `save_receipt` with a receipt id made once per scan (a retry never saves twice), then `ScanSaved` (the photo is kept) and the expenses reload. **Screen** (ScanResult.dc.html): photo thumbnail in the header (tap → full-screen pinch-to-zoom, `InteractiveViewer`); receipt card (badge, merchant, date or "Tarih okunamadı", total; tap → "Fiş bilgileri" sheet for merchant and date); green AI note or a live warning banner; item rows with category tag, warning highlight ("Fiyat okunamadı", "Miktar ile fiyat tutmuyor") and Ben/Ortak (Ortak disabled, "yakında" hint); item sheet (name, "Fişte: …", amount, category, delete) and "+ Ürün ekle"; "Benim payım / Ortak"; Kaydet with the block reason or save error above it. Closing with edits asks first; closing without saving deletes the photo. After saving: Home + "Fiş kaydedildi · N ürün · ₺…". Tests: 26 new (251 in total). |
| 20 | Merchant logos (Brandfetch Logo API) | — (not committed) | Known Turkish chains show their official logo instead of the text badge, on Home, Geçmiş and Tarama Sonucu. **Matching** `merchantDomain` (pure, unit-tested): whole words of the merchant/title, then the whole badge; Turkish-aware, case-insensitive, also dotless receipt spellings ("SOK", "BIM"). Domains checked on the real sites and on Brandfetch: BİM, ŞOK (sokmarket.com.tr), A101, Migros, Macrocenter, CarrefourSA, File, Metro, Getir, Bizim Toptan, Tarım Kredi, Mopaş, Happy Center, Gratis, Rossmann (Hakmar Express and Watsons have no Brandfetch icon, so they keep the badge). **Widget** `MerchantLogo`: `Image.network` of `cdn.brandfetch.io/domain/<d>/w/../h/../fallback/404/icon?c=<Client ID>`; the text badge shows while loading, on error/offline, for unknown shops and when `BRANDFETCH_CLIENT_ID` is missing. **Memory cache only:** Brandfetch's terms forbid storing logo images, so they live in Flutter's in-memory image cache (once per app run), never on disk; no new package. Only the public Client ID is used, never an API key. Tests: 13 new. |
| 21 | One rule for the expense row's leading tile | — (not committed) | Paid-bill expenses showed a text badge ("El", "Dğ") while manual ones showed a category icon. Now `ExpenseLeadingTile` (Home, Geçmiş) decides in one place: known chain's **logo** → **bill type icon** (same icon and colors as Faturalar) → **text badge, receipts only** → **category icon** (manual and bank: bank SMS merchant names are messy). **Bill type:** read from the linked bill itself: the expenses query embeds `bills(type)` through `bill_id`, like `categories(key)`. One source of truth, no migration, and bills paid before this change get their icon too. `BillType` moved to `core/models` (expenses use it; `bill.dart` re-exports it) and lost its badge text; `mark_bill_paid` now gets `p_badge: null`, and an old stored badge on a bill expense is ignored. Tests: 10 new. |
| 22 | Ortak Ev, part 1: groups list, create, join, invite code | — (not committed) | Phase 3 starts (plan: tasks 22–28). **Data** `features/groups/`: `Group`, `GroupMember`, `MemberBalance`, `GroupDetails`; `GroupsRepository` reads `groups`, `group_member_profiles()`, `group_balances` and this month's group expenses (four reads in parallel, RLS: current members only) and calls `create_group` / `join_group`; function errors (`invalid_invite_code`, `group_name_required`…) get Turkish messages. `myGroupsProvider` reloads after create / join. **Screen** (Groups.dc.html): "Sana borçlu / Senin borcun" over all groups, a card per group ("3 kişi · Kasım: ₺10.940", my balance pill +/−/Denk, member avatars and names), empty state, pull to refresh. **Grup oluştur** sheet: name → the invite code with **Kopyala** (Flutter's Clipboard) and **Paylaş** (`share_plus` 13.3.1, Android share sheet). **Kodla katıl** sheet: the field keeps only code characters (upper case, no 0/O/1/I, 6 max); wrong code → message; already a member → "Zaten … grubundasın." Group detail is still a placeholder (task 23). New theme color `dangerSoft`. Tests: 17 new (fake groups repository + the mockup's groups as sample data). |
| 23 | Ortak Ev, part 2: group detail | — (not committed) | GroupDetail.dc.html. **Logic** `simplifyDebts` (pure, unit-tested): net balances → the fewest payments (largest debtor pays largest creditor; integer kuruş; ties by user id; at most n − 1 payments; members who left included). **Screen:** header with "Üye davet et" (invite code: copy / share); green hero "Toplamda sana borçlular" / "Toplamda borcun" / "Hesaplar denk" with "Kasım ortak harcama: … · kişi başı …"; **Hesaplaşma** rows ("Ahmet → sana ₺275", "Sen → Elif ₺120") with **Ödendi** only for the receiver (confirm → a `settlements` row → balances reload); **Kim ne kadar ödedi?** bars (this month); **Üyeler** (Kurucu label; the owner removes others after a confirm, their balance stays as "Yusuf (ayrıldı)"); **Gruptan ayrıl** (refused with "Önce hesaplaş" while the balance isn't ₺0; otherwise a confirm that says who becomes owner or that the group closes). Joining with a code now opens the group. The shopping list card is left out (optional, later); "Ortak gider ekle" comes with task 25. Tests: 16 new. |
| 24 | Ortak Ev, part 3: migration 0011 + RLS checks | `d417573` (run: 59 / 59) | `supabase/migrations/0011_groups_app_flow.sql`: (1) `group_member_profiles` also returns members who left, with `left_at` (a removed member who owes keeps a name); (2) `leave_group` refuses while your balance isn't 0 (`settle_before_leaving`); (3) the settlements insert policy lets the other person be a member who left (0004 wanted both current, so a removed member's debt could never be marked paid); (4) `save_receipt(…, p_group_id)`: "Ortak" items become a group expense through `add_group_expense` in the same transaction as the receipt and the personal expense; the discount is split between the Ben and Ortak sides by their totals, leftover kuruş to the larger side (Ben on a tie); a retry returns the same expense; (5) `mark_bill_paid` creates a group expense for a group bill (paid by the caller, equal split); (6) `undo_bill_paid` on a group bill only by whoever paid it (`only_payer_can_undo`), because only they can delete its expense. `rls_check.sql`: 14 new checks (59 in total); the old "owner leaves" steps now settle first. `database.md` and `supabase/README.md` updated. App code is unchanged; the old 9-argument `save_receipt` call still works (`p_group_id` defaults to null). |
| 25 | Ortak Ev, part 4: my share on Home, "Ortak ev" on Gider Ekle | `12764ee` | **My share:** `ExpenseRepository.fetchMyShares` loads the group expenses I have a share in (`expense_shares!inner(share_kurus)`, filtered to me), loaded together with the personal ones and merged newest first. `Expense` gets `groupId`, `shareKurus` and `myAmountKurus` (share, or the whole amount). Home's "harcanan" and remaining, Bütçe progress and alerts, Geçmiş's month total and the row amounts use `myAmountKurus`; a shared row's subtitle reads "Market · Ortak · toplam ₺640". What I paid for others shows on Ortak Ev as owed to me, not as spending. **Gider Ekle:** `OwnerToggle` enables "Ortak ev" when I'm in a group (otherwise disabled with "Ortak gider için önce Ortak Ev sekmesinden bir gruba katıl."); with two or more groups "Hangi grup?" chips, with one it's chosen by itself; a preview line with the split ("Kuzeykent Evi · 3 kişi · senin payın ₺213,34, diğerleri ₺213,33", `equalSplit`, the same rule as `add_group_expense`); saved through the `add_group_expense` RPC, then the groups reload. **Group detail:** "Ortak gider ekle" opens Gider Ekle with that group (`/add-expense?group=<id>`); "Ödendi" is offered for a member who left too (0011); leaving reloads the expenses. The Faturalar sheet and Tarama Sonucu still show "yakında" (tasks 26–27). Tests: 12 new (319 in total). |
| 26 | Ortak Ev, part 5: receipt items marked "Ortak" (Tarama Sonucu) | `93f1fef` | **Toggle:** each row's `MiniOwnerToggle` switches Ben ↔ Ortak when I'm in a group (as in the mockup: Ben filled dark, Ortak filled green); without a group "Ortak" is dimmed and a tap explains "Ortak gider için önce Ortak Ev sekmesinden bir gruba katıl." Switching keeps an item's warning (`ScannedItem.withShared`, `ReceiptDraft.setShared`). **Group:** with Ortak items, "Hangi grup?" chips (two or more groups; one group is chosen by itself) and the line "Kuzeykent Evi · 3 kişi · toplam payın ₺186,63" (Ben part + my equal share of the Ortak part, leftover kuruş to me as the payer). Kaydet reads "Kaydet ve böl" and waits for a group ("Ortak ürünler için bir grup seç."). **Save:** `save_receipt` gets `p_group_id` (0011): the personal and the group expense in one transaction; the groups reload; SnackBar "Fiş kaydedildi · 6 ürün · payın ₺186,63". **Split rule:** `splitReceipt` now splits the receipt discount between the two sides like 0011 (`splitDiscount`: by side totals, rounded down, leftover kuruş to the larger side, Ben on a tie), so the app shows exactly what is saved; the per-item `allocateDiscount` is removed. A test repeats the rls_check receipt (3743 / 13597). Tests: 8 more (327 in total). |
| 27 | Ortak Ev, part 6: shared bills | `4aacce0` | **Load:** `fetchBills` reads my personal bills and the bills of my current groups (`user_id = me or group_id not null`; RLS shows group bills only to current members). `Bill` gets `groupId` and `paidBy`. **Add:** the Yeni ekle sheet's "Kime ait?" enables "Ortak ev" for a bill when I'm in a group, with the shared `GroupPicker` ("Hangi grup?", also used now by Gider Ekle and Tarama Sonucu) and "Kuzeykent Evi · 3 kişi · ödeyen kişi eşit böler"; the row is inserted with `group_id`. Recurring items stay personal ("Ortak tekrarlanan giderler yakında."). **Faturalar:** a group bill reads "Son ödeme 18 Kas · Ortak · Kuzeykent Evi"; one another member paid shows "Ahmet ödedi" and can't be tapped. "Bu ay sabit giderler" and "Bekleyen" count my equal share of group bills. **Pay:** the sheet shows "Kuzeykent Evi · 3 kişiye bölünür · payın ₺100,00"; `mark_bill_paid` (0011) creates the group expense, then the expenses (my share) and groups (balances) reload. "Geri al" appears only in the payer's SnackBar; the database refuses anyone else (`only_payer_can_undo`, Turkish message). Joining or leaving a group reloads the bills. Tests: 6 new (333 in total). |
| 28 | Ortak Ev, part 7: docs | `578ab1b` | Phase 3 (tasks 22–27) wrapped up in this file: the "Not done yet" lists no longer say "Ortak" is disabled, the Ortak Ev limits have their own section below, and the database section lists 0010–0011 as applied. `database.md` and `supabase/README.md` were already updated in task 24. Docs only, no code change. |
| 29 | Shared rent (recurring group items) | `b06ed6a` | **Database** `0012_group_recurring.sql`: `recurring_expenses.payer_id`; only the group **owner** creates, edits or stops a group item, with a current member as payer (stopping works after the payer left); `guard_recurring_update` (creator and group never change); `record_group_recurring()`: this month's expense of every due group item of my groups, **paid by the item's payer** and split equally between the members current at that moment (leftover kuruş to the payer). Security definer (the expense row belongs to the payer); month and day from Turkey time on the server; a lock on the group + `on conflict (recurring_id, recurring_month) do nothing`, so it is recorded once, whoever opens the app first. **Payer left:** the item is skipped (never moved to someone else) and shows "Ödeyen gruptan ayrıldı" until the owner picks a new payer. `rls_check.sql`: 14 new checks (73 in total). **App:** the recurring sheet's "Kime ait?" enables "Ortak ev" for groups I own (members see "Ortak tekrarlanan gideri yalnızca grup kurucusu ekleyebilir."), `GroupPicker` + new "Kim ödüyor?" chips (`PayerPicker`, Sen by default) + "Kuzeykent Evi · 3 kişi · Ahmet öder, eşit bölünür". `fetchRecurring` loads my items and my groups' (RLS: current members). `ExpensesNotifier` records shared items next to the personal ones: when one is due and missing from my shares it calls the RPC and reloads (balances too). Faturalar "Her ay otomatik": "Her ayın 1'i · Ortak · Kuzeykent Evi · Ahmet öder" / "Sen ödersin"; "Bu ay sabit giderler" counts my share (as payer with the leftover kuruş). Tapping a shared row opens `RecurringDetailSheet`: the owner edits amount, day and payer or stops it (confirm; this month's expense stays), members see it read-only ("Yalnızca grup kurucusu değiştirebilir."). **Reminder:** an in-app card on Home and Faturalar while "Son ödeme günü hatırlat" is on: "Kira yarın — ₺8.000 (Kuzeykent Evi)" for items due tomorrow that I pay (a shared item only for its payer), also across a month end. Shared helpers: `showConfirmDialog` (core), `DayOfMonthPicker`, `groupById` / `GroupDetails.memberOf`. Tests: 18 new (351 in total). |
| 30 | Item-level budget for receipts | `fbdc7cc` | **Rule** (Dart `receiptCategoryParts` in `core/models/receipt_category_parts.dart`, the same in SQL): an expense from a receipt counts its side's items (Ben items for my expense, Ortak items for the group one) per category; the receipt discount comes off the **largest** category (ties by key), and if it is bigger the rest comes off the next one, never below ₺0; for a group expense the parts are scaled to my share (rounded down, leftover kuruş to the largest). Expenses without items count under their own category. One rule for all receipts, old ones too, with no data change. **Database** `0013_item_category_budget.sql`: `monthly_category_totals` rewritten with this rule (before, the discount was spread proportionally); same columns. `rls_check.sql`: 4 new checks (77 in total). **Edge Function:** an unknown item category falls back to the receipt's category (the most expensive item with a valid one, else `diger`); the prompt says each item has its own category. Deno: 35 passing. Needs a redeploy. **App:** the expenses query embeds the receipt's items (`receipts(receipt_items(…))`), so `Expense.categoryParts` gives my amount per category; Bütçe, the Home budget alerts and the Gider Ekle 80% SnackBar use it. Geçmiş/Home keep one row per receipt; tapping a receipt row opens the new **Fiş** detail (`/receipt/:id`): logo or badge, merchant, date, item count, total, the photo (a 5-minute signed URL from the private bucket; hidden if it can't load), items with their category and Ben/Ortak, Fiş indirimi, Toplam; with Ortak items also Sadece bana, Ortak and **Toplam payın** (only mine + my share of Ortak, equal to the sum of Bütçene etkisi); and "Bütçene etkisi" (what the receipt adds to each category for me). Tarama Sonucu already let you change an item's category (now covered by a test). Tests: 17 new (368 in total). |
| 31 | Reset buttons in Profil | `bff774e` | Two buttons under a new "Veriler" section; the account (login, name, settings) always stays, and so does `receipt_scans` (the daily limit). **"Harcamalarımı sıfırla"** (orange; confirm dialog "Emin misin?" listing what is deleted and what stays): personal expenses, personal bills, personal recurring items, budget limits, bank transactions, AI insights, receipts and their photos; income → 0. Group data is not touched (group expenses and shares, group bills and recurring items, settlements, membership). **A receipt linked to a group expense is kept** (other members open it): its Ben items and my personal expense go, its total becomes the group expense's amount and its discount the Ortak side's part; the photo stays (only I can open it). **"Her şeyi sıfırla"** (red): the same, then leaves every group with the `leave_group` rules (ownership to the oldest member, the last member closes the group, past expenses stay with my name as left). Blocked while my balance in a group isn't 0: "Önce <grup> grubunda hesaplaş" (checked in the app on the loaded groups, and by the database). A warning sheet; the button works only after typing exactly `SIFIRLA`. **Database** `0014_data_reset.sql`: `reset_personal_data()` and `reset_everything()`, security definer, `search_path = ''`, no user parameter (only `auth.uid()`'s rows), one transaction each; they return the photo paths. **Photos** are deleted by the app through the Storage API as the user, after the database commit (SQL can't delete Storage files; the owner-delete policy limits it to my folder). If that fails, the photos stay in my private folder and the reset still counts. After a reset `AuthNotifier.reloadData()` starts a new session for the same user, so every screen loads again and shows its empty state. `rls_check.sql`: 8 new checks (85 in total). Tests: 8 new (376 in total). |
| 32 | Scan utility bills with the receipt camera | `dfac0de` | Fiş tara reads any paper: the function now returns `document_type` (`receipt` / `bill` / `unknown`). **Receipt** → Tarama Sonucu as before. **Bill** → new "Faturayı kontrol et": Tür (6 types, **Telefon** is new), Şirket, Ödenecek tutar, Son ödeme tarihi, Dönem, Kime ait? (Sadece bana / Ortak ev + group, like the bill sheet). Saved as an **unpaid bill** in Faturalar ("Elektrik · CK Enerji", "Kasım 2026 · Son ödeme 28 Kas"), with the photo as proof; Faturalar opens with "Fatura kaydedildi · …". **Unknown** → "Bu bir fiş ya da fatura gibi görünmüyor." A missing due date (or amount) blocks Kaydet with a warning banner until it's filled. **Switching type**: "Fatura mı?" on Tarama Sonucu / "Fiş mi?" on the bill screen move the same photo and the values already read to the other review, without a new scan (no extra daily-limit use); one review route shows either screen, so the photo is never deleted while switching. **Duplicate warning**: same type + company (case and spaces ignored) + period + amount as a saved bill → "Bu fatura zaten kayıtlı: … Yine de kaydedilsin mi?". A retried save sends the same phone-made id, so it never creates a second bill. **Privacy (KVKK)**: the schema has no field for a subscriber / installation number, address, name or ID; the prompt forbids them; the function builds the answer from a whitelist and strips 5+ digit runs from the company; the database refuses a company with 6+ digits in a row. **Function**: `bill.ts` (`toDocument`, `toBillContract`, `parseDueDate`, `parsePeriod` for "Kasım 2026" / "11/2026" / a reading range, `cleanCompany`), `schema.ts` (schema + answer check, apart from the SDK so tests can import them); amounts use the same `parseTurkishAmount`, dates the same `readDate`. Same daily limit and scan log. Deno: 51 passing (16 new). **Database** `0015_bill_scanning.sql`: `bill_type` + `telefon` (outside the transaction), `bills.company` / `period_month` / `image_path` (checks: clean company, 1st of the month, photo in the creator's folder), `guard_bill_update` covers them, `reset_personal_data` also returns personal bills' photos. `rls_check.sql`: 6 new checks (91). **Accuracy script**: also reads `receipt-photos/bills/` (+ `bills/expected.json`): detected as bill, type, amount and due date right, privacy keys; receipts are checked to be detected as receipts. Tests: 23 new (399 in total). |
| 33 | Rapor screen + AI monthly report | `f656810` | **Rapor** (Report.dc.html, plus what the task asked for): "‹ Kasım 2026 ›" one month at a time (no future months; ‹ stops at the month of the oldest expense). Summary card: "Toplam harcama", "Geçen aya göre -%8" chip, a **donut** (drawn with `CustomPainter`, no chart package) with the design's legend (4 categories + Diğer). **"Son 6 ay"** bars (the selected month highlighted with its amount; tapping a bar opens that month). **"Kategoriler"**: amount, "%34 · bu ay", "↑ %12" / "↓ %8" / "Yeni" / "Aynı". Only my share of shared expenses counts and receipts count per item category (`Expense.categoryParts`, the same rule as `monthly_category_totals`); percents are rounded half up with integer math, the same as the function. Empty month → "Bu ay harcama yok", AI button disabled. Theme: `AppTextStyles.amountReport`, `CategoryColor.chart` (Market and Yeme-İçme use the design's brighter tones; Yeme-İçme's brown text was too close to Kira's). **"✦ AI yorumları"**: "AI raporu oluştur" → 2–4 cards (bold title + text); a saved report is read from `ai_insights` and shown without calling the model, with "Oluşturuldu: …" and "Yenile". **3 generations per user per day in total** (oluştur + 2 Yenile; the next shows "Bugün en fazla 3 rapor oluşturabilirsin. Yarın tekrar dene."), enforced in the database. **Edge Function `monthly-report`**: the user's token (no service role); the model gets **only numbers** (totals, changes, percents, limits, income, a month-end forecast, all computed on the server) and fixed category names: no merchant, item, group, person, note or custom category name; every number the model writes must be in the input, otherwise the sentence is dropped, and with fewer than 2 cards left it asks once more. Same model constant as scan-receipt (`functions/_shared/gemini.ts`). Deno: 15 tests (aggregation, privacy whitelist, number check, the daily limit and the retry). **Database** `0016_ai_reports.sql`: `ai_insights.title`, `ai_report_runs`, `claim_ai_report_run()`, `save_ai_report()`; `rls_check.sql` 6 new checks (97). Tests: 17 new (416 in total). |
| 34 | Bank SMS → suggestions on BankAlert (Android) | `d26bea4` | Details: [`docs/bank-sms.md`](bank-sms.md). **Parsing only on the phone, with rules** (`features/bank/data/sms_parser.dart`); no SMS text goes to Gemini or the server. Only bank, merchant, amount, date/time and kind are kept; the raw SMS, şifre/OTP, reference, balance, card and account numbers are never stored or logged (card masks and 4+ digit runs are stripped from the merchant; the database refuses 6+ digits). **Ziraat verified** with the user's two real messages: the online-payment code SMS → a candidate tagged **"Online ödeme (onay kodu)"** (the payment may still fail); an incoming havale → ignored. General purchase rules for other Turkish banks are **unverified**. Havale/EFT/FAST, money in, balance, campaigns and login codes are ignored. Amounts: `parseTurkishAmount` ported from `amounts.ts` (same tests). **Nothing is saved automatically**: BankAlert ("Banka harcamaları") lists the candidates (merchant, amount, date, bank, suggested category) with **Kaydet** (category chips, Sadece bana / Ortak ev + group) or **Yoksay**. Same amount on the same day as an existing expense → the design's sheet "Bu harcama zaten kayıtlı olabilir" (birleştir = `merged`, no new expense / ayrı ekle). The same SMS twice → one candidate (`fingerprint`, unique in the database; Yoksay is permanent). **"SMS yapıştır"** works without the permission and on any phone. **Android**: Kotlin platform channel in `MainActivity.kt` (no package): permission, inbox (last 30 days, on start and resume, pull to refresh), new SMS while the app is open; `READ_SMS` + `RECEIVE_SMS` in the manifest (Google Play restricts them; fine for a sideloaded APK). **Profil**: the switch explains first, then asks; declined → stays off with a message; "don't ask again" → Android settings; a "Banka harcamaları" row with the pending count. **Home**: "N banka harcaması onay bekliyor" banner when there are any (not in Home.dc.html). `SavedSwitch.onSave` may return null (cancelled, the caller explained why). **Database** `0017_bank_sms.sql`: `bank_transactions` drops `card_last4`, `message_hash` → `fingerprint`, new `kind`, a clean-merchant check, `save_bank_expense()` (expense + 'added' in one transaction, safe to retry); `rls_check.sql` 6 new checks (103). Tests: 41 new (457 in total). |
| 35 | Phone notifications (Android): bill + rent reminders, bank SMS while the app is closed | `5b23c40` | Packages `flutter_local_notifications` **22.0.0** + `timezone` 0.11.2 (23.x needs compileSdk 37 / a newer AGP; 22.0.0 has the same API and builds with SDK 36); core library desugaring in `android/app/build.gradle.kts`. **Reminders** are planned on the phone by the pure `planReminders` (`features/notifications/data/reminder_planner.dart`): an unpaid bill 3 days before and on the due day at **10:00 Turkey time** (`Europe/Istanbul`) — "Elektrik faturası 3 gün sonra — ₺300" / "… bugün son gün — ₺300"; a group bill for every **current** member (" (Ev adı)" added); a recurring item the day before (shared: only its payer, the same rule and text as the in-app card); past times skipped, at most 60. `reminderSyncProvider` re-plans whenever bills, recurring items, groups or the switch change (paid → cancelled, new amount/day → rescheduled) and fetches bills fresh on resume (a bill another member paid is cancelled); switch off or sign-out → all cancelled. **Inexact alarms** (`inexactAllowWhileIdle`): no exact-alarm permission; Android may show them a few minutes late. The plugin's boot receiver restores them after a reboot. **Bank SMS while the app is closed**: `BankSmsReceiver.kt` (manifest receiver, `BROADCAST_SMS`) starts a headless Flutter engine and hands the SMS to `bankSmsBackground` in `main.dart`, which uses the **same Dart `parseBankSms`** (Kotlin never parses, so the rules can't drift); only a purchase shows "Yeni banka harcaması" / "Kent Kart Isletme ₺105" (merchant + amount only, also on the lock screen); the same SMS twice replaces its notification; nothing goes to the server (tapping opens Banka harcamaları, which reads the inbox). On only while signed in + bank switch on + SMS permission. **Permission** (Android 13+ `POST_NOTIFICATIONS`, Kotlin `payim/notify` channel, shared `PermissionGate.kt`): explanation first, then Android; declined → the reminders switch stays off with a SnackBar; "don't ask again" → settings. The bank switch also asks, but stays on if declined. **Profil**: new "Bildirimler" card with "Son ödeme günü hatırlat" (same setting as Faturalar), a "Telefon bildirimleri kapalı · İzin ver" line, and a MIUI autostart hint on Xiaomi/Redmi/POCO only. **Tap** opens Faturalar or Banka harcamaları (from a cold start: after the splash, on top of Home). No SQL. Tests: 48 new (505 in total). |

| 36 | Pre-demo review | `41303ec` | Read-only review: [`docs/review.md`](review.md) with the findings (Kritik 1, Önemli 4, Küçük 9), the cross-checks, a pre-demo checklist and a phone walkthrough. Docs only. |
| 37 | Review fixes + delete / edit expenses | — (not committed) | **Ö1:** a bank SMS without a date in its text now has a fingerprint with the **day** (and no bank), so the inbox, the live SMS and a paste (no sender → "Banka") give one candidate; Ziraat (date in the text) keeps the minute. Two identical purchases on one day from such a bank count once (the second can be added in Gider Ekle). **Ö2:** `core/providers/today_provider.dart`: `todayProvider` (date only; changes only on a new day) and `currentMonthProvider`, refreshed by a timer just after midnight and on every resume (`todayRefreshProvider`, kept alive by App; the clock is injectable for tests). Home, Bütçe, Faturalar (statuses, "Kira yarın"), Geçmiş (Bugün/Dün, the month total), Rapor (default month, › limit), Ortak Ev (this month's totals) and the expense list use it; a new day that makes rent etc. due records it while the app stays open. **Ö3:** a failed AI report (`model_failed` / `model_timeout`) gives its run back (`refund_ai_report_run`), so only reports that worked count toward the 3 a day; at most 6 attempts a day in total, and a saved report can't be refunded. **Delete / edit:** tapping a non-receipt row (Geçmiş, Home) opens an expense detail sheet: personal manual or bank → **Düzenle** (Gider Ekle in edit mode: amount, category, title, date; "Gider güncellendi") and **Sil**; a personal receipt → Sil from the Fiş detail (a trash icon; the receipt, its items and photo go; with an Ortak side only my side goes and the group keeps its part); a group expense → Sil for the payer only ("Grup bakiyeleri değişecek."), others see no button; a paid bill → "Faturalar'dan 'Geri al' ile geri alabilirsin."; a recurring expense → "Tekrarlanan gider. Durdurmak için Faturalar > Her ay otomatik.". **"Silindi · Geri al"** only for a plain personal (manual / bank) expense (saved again with a new id); receipt and group deletes show "Silindi." without undo. The server enforces the rules (`delete_expense`). **Large amount:** over ₺20.000 (`core/utils/amount_check.dart`) Gider Ekle (add and edit), Tarama Sonucu, Faturayı kontrol et and BankAlert's Kaydet ask "Tutarı kontrol et" (Düzelt / Kaydet; a warning, not a block). **Docs:** database.md Decision 5 (no card digits, plain fingerprint) and the new functions, the 0005 comment in scan-receipt. **Database** `0018_expense_delete_ai_refund.sql`: `delete_expense()`, `ai_report_runs.refunded_at`, `refund_ai_report_run()`, `claim_ai_report_run` / `save_ai_report` replaced; `rls_check.sql` 14 new checks (117). Deno: 20 passing in monthly-report (5 new). Tests: 33 new (538 in total). |
| 38 | Split between chosen members ("Kişi…") | `a738598`, fix `eb22d24` | Receipt items: Ben / Ortak / **Kişi…** with a member picker; Gider Ekle: **Eşit böl / Kişiye özel**. **Database** `0019_custom_split.sql`: `receipt_items.shared_with`, `add_group_expense_shares()` (positive integer shares of current members that add up to the amount); the receipt discount is split proportionally, the same rule in SQL and Dart. Budget and Rapor count only the items I'm on; old data unchanged. Fix: Tarama Sonucu shows one row per member + Toplam, the Fiş detail shows the shares saved in the database, the Kişi chip shows the name. `rls_check.sql` 117 → 123. |
| 39 | Custom categories + combined budget limits | `6826e83` | **Kategoriler** (Profil): create / edit / delete with icon and color, "+ Yeni" chip in Gider Ekle; deleting moves its expenses, items and recurring items to Diğer in one transaction. **Database** `0020_custom_categories_budgets.sql`: `save_category` / `delete_category`; `budget_limits` replaced by `budgets` + `budget_categories` (one limit for several categories, a category in at most one limit, enforced by the database), `save_budget`; alerts on the limit's total. `monthly-report` reads the new tables (redeploy). `rls_check.sql` → 136. |
| 40 | Reminder settings + background permissions | `916949c` | **Hatırlatma ayarları:** days before (1–14), every N days, 1–3 times, live preview; each member's phone uses their own settings for group bills; defaults unchanged. Battery-optimization exemption and the maker's autostart screen (Xiaomi, Samsung, Huawei, Oppo, Vivo, OnePlus). **Database** `0021_reminder_settings.sql`: `profiles.reminder_days_before` / `reminder_every_days` / `reminder_times` with checks (`valid_reminder_times()`). `rls_check.sql` → 142. |
| 41 | Warn before saving into a past month | `c62a236` | A receipt or bank expense dated in an earlier month asks first (`past_month_dialog.dart`): "Kasım'a kaydet" / "Bu aya kaydet" / "Tarihi değiştir"; the year is shown when it isn't this year (catches misread years). "Bu aya kaydet" counts it today while the receipt keeps its printed date. No migration. |
| 42 | Hesap defteri (person-to-person ledger) | `6ddae37`, signs `79df021` | Ortak Ev shows one balance per member (green / red, "+₺" / "−₺"), no debt simplification. Tapping a member opens the **Hesap defteri**: lines from receipts ("Ortak kısım adı", Kişi items), bills, rent and manual lines ("+ Satır ekle"); only the creditor ticks ✓ (and can untick); paid lines stay dimmed. **Database** `0022_ledger.sql`: `ledger_entries`, `receipts.shared_label`, line-linked `settlements`, `group_ledger()`, `my_pair_balances()`, `set_line_paid()`, `save_ledger_entry()` / `delete_ledger_entry()`; manual lines count in `group_balances`. `rls_check.sql` → 151 (19 tables with RLS). |
| 43 | Receipt year read as last year | `e70882d` | The prompt gets today's date (Istanbul). The server moves a date from last year into this year when that day is at most 60 days ago (`correctReceiptYear`, warning `year_corrected`); Tarama Sonucu shows "Yıl düzeltildi". No migration; `scan-receipt` redeployed. |
| 44a | "Kim ödedi?" on Tarama Sonucu | `0abe835` | An "Ödeyen" picker under the merchant card: another member can be the payer. Then the receipt is one group expense paid by them, with no personal expense for me; items default to Ortak. **Database** `0023_receipt_payer.sql`: `expenses.created_by` (who entered it, apart from who paid), `save_receipt` with a payer; the payer or the creator can delete. `rls_check.sql` → 155. |
| 44b | Approval of entries about me | `9e2a54c` | An entry someone else creates about me counts only after I approve it: a manual Ortak expense, a receipt someone else entered with me as payer, a manual ledger line (again after every edit). "Onay bekleyenler" on Ortak Ev with Onayla / Reddet (with a reason); the creator sees "Reddedildi" and can "Tekrar gönder" or delete. Pending entries are not in balances, Home, Bütçe or Rapor; bills and rent count at once. Leaving a group and "Her şeyi sıfırla" are refused while something is pending. **Database** `0024_approval.sql`: `approval` + `reject_reason` on `expenses`, `expense_shares`, `ledger_entries`, the approval triggers, `my_approvals()`, `respond_approval()`, `resubmit_expense()`. |
| 45 | Notification center | `9e2a54c`, fix `09083f4` | A bell with an unread badge on Ana Sayfa and the **Bildirimler** page (Bugün / Dün / Son 7 gün / Daha eski), built from existing data: approvals, ✓ paid lines, bills, rent, bank SMS, budget limits, members. A tap opens the screen where the action happens. "Geri al" SnackBars close after 5 s. **Database** `0025_notifications.sql`: `profiles.notifications_seen_at` (server time), `approval_at` times, `my_notifications()`, `mark_notifications_seen()`. `rls_check.sql` (44b + 45) 155 → 170. |
| — | UI text cleanup (by Antigravity) | — (not committed) | TDK spelling, unified terms (Kurucu, Tekrarlanan gider, Ortak Ev, Alacağın/Borcun…). |
| 46 | Security fixes: database + `scan-receipt` | — (not committed) | Findings of [`docs/security-audit.md`](security-audit.md) (status of all 22 there): 12 fixed, 2 partly, 8 deferred, no false positives. `0026_security_fixes.sql`: money rows are written only by functions that check the caller. No direct `settlements`, `receipt_items` or `receipt_scans` writes; an expense's receipt / bill / recurring links are fixed; a bill's paid state changes only through Öde / Geri al, and a paid bill can't be deleted; group functions lock the group before the membership check; removing a member changes the invite code. `mark_bill_paid`, `undo_bill_paid`, `save_receipt` and `delete_expense` became security definer with the RLS checks written out. **New behavior:** a group bill paid by the person who added it waits for the others' approval. `scan-receipt`: the scan is counted before Gemini is asked; split into `handler.ts` / `db.ts` with tests. No app change, no new APK. `rls_check.sql` 170 → **192**, run on a local Postgres 17 with stand-ins for Supabase Auth and Storage; 593 Flutter and 84 Deno tests pass. |
| 48 | Email verification + password reset with a 6-digit code | `eb474f2` | "Confirm email" was off, so a fake address could sign up. **E-postanı doğrula** (`verify_email_screen.dart`): after Kayıt ol, and from Giriş when the email isn't confirmed (a fresh code is sent first); `verifyOTP` type signup → Home; "Kodu tekrar gönder" with a 60 s countdown (`ResendCodeButton`). **Şifremi unuttum** (`forgot_password_screen.dart`, replaces "Yakında"): e-posta → code (`verifyOTP` type recovery) → new password (`updateUser`) → Home. The recovery code already signs Supabase in, so `AuthNotifier` holds auth events until the new password is saved; Back after the code signs out. New `AuthFailureKind`s: invalidCode (`otp_expired`; Supabase gives the same code for wrong and expired), samePassword, emailNotAuthorized (built-in mailer). Dashboard, templates, SMTP and existing users: [`docs/email-auth-setup.md`](email-auth-setup.md). No migration, no new package. |
| 49 | Resume on the same screen after switching apps | — (not committed) | **Cause (checked on the Redmi, MIUI):** not our Dart code (nothing rebuilds the router or resets auth on resume; the resume listeners only refresh data). MIUI **kills Payım's process in the background**: `dumpsys activity exit-info` lists `reason=OTHER KILLS BY SYSTEM description=camera boost` (another app opening its camera, e.g. WhatsApp) at 240–490 MB. The app had no state restoration, so a killed process came back on the splash. **Fix:** Flutter state restoration (no package). `restorationScopeId` on `MaterialApp.router`, `GoRouter`, the tab shell and its 4 branches, and `restorationId` on `fadePage`, so the route stack (pushed screens too) comes back. Gider Ekle keeps its draft (amount, category incl. custom, date, owner, group, people, note) as one restorable JSON. An open Tarama Sonucu / Faturayı kontrol et comes back **as scanned, without edits**: `PendingScan` (photo path, the same receipt / bill id, the function's JSON) is kept by Fiş tara; on restore `ScanController.restore` downloads the photo again (`ReceiptRepository.downloadPhoto`) and reopens the review; if the photo can't be downloaded it is deleted and the scan fails. Preventive: `MainActivity.onCreate` closes a duplicate launcher copy (Android bug after the installer's "Open"; not reproduced over adb). Verified on the phone with the release APK: `am kill` in the background → back on Gider Ekle with the draft, and on Geçmiş. 608 tests pass. |
| 50 | Undo a self-paid group bill that waits or was rejected | — (not committed) | Since 0026 a group bill paid by the person who added it waits for the others. If they rejected it, the payer could only resend it: "Geri al" was offered only right after paying and "Sil" is refused for a bill's expense. `undo_bill_paid` already allowed it (only the payer, any approval state), so the server rule is unchanged. **Database** `0027_approval_bill_id.sql`: `my_approvals()` also returns the expense's `bill_id` (dropped and created again; older apps ignore the column). **App:** `ApprovalItem.billId`, `isUndoableBill` (outgoing, not approved, has a bill) and `undoableBillIds`. Ortak Ev's rejected card of a bill shows **"Ödemeyi geri al"** instead of Sil; in Faturalar such a paid bill (pending or rejected) is tappable. Both ask "Ödemeyi geri al?" (shared `confirmUndoBillPayment`), then the expense goes and the bill is unpaid again ("Ödeme geri alındı"). `rls_check.sql` 192 → **193** (C rejects, A sees the row with the bill id, B gets `only_payer_can_undo`, A undoes, then pays again for the later cases). Tests: 2 new (610 in total). |
| 51a | English language: setup, language switch, formatting, Home + Auth + Profil | `dc0bbe0` | Flutter gen-l10n (`l10n.yaml`, `lib/l10n/app_tr.arb` is the source, `app_en.arb`; generated `app_localizations*.dart` in the same folder). `intl` and `shared_preferences` became direct dependencies (both were already in the lock file). `core/l10n/`: `AppLanguage` (tr / en), `context.l10n` for widgets, `currentL10n` for code without a context (error messages, validators), and the global `appLanguage` that the formatters read. **Choice:** `appLanguageProvider` (profile/providers/language_provider.dart): the profile's language, else the one saved on the phone (SharedPreferences, read in main() before the first frame), else English on an English phone, otherwise Turkish. A profile value wins and is copied to the phone (a second phone). **Profil › Dil** opens a sheet (Türkçe / English); it switches at once, keeps it on the phone, then saves `profiles.language` (a failure only shows a SnackBar). **Formatting:** `formatKurus` tr `₺1.234,56`, en `₺1,234.56` (integer math, optional `language:`); date helpers renamed `formatDate` / `formatDayMonth` / `formatMonth` / `monthName`, Turkish or English month names. Texts moved: Home, Auth (onboarding, Giriş, Kayıt, E-posta doğrula, Şifremi unuttum, auth errors, validators), Profil (with its sheets and reset buttons), the shared widgets (bottom nav, Tekrar dene, Vazgeç, Kaydet, large-amount dialog, owner toggle) and `error_messages.dart`. The bottom-nav tab is "Shared" in English ("Shared home" overflowed). **Database** `0028_profile_language.sql`: `profiles.language` (null / tr / en). `rls_check.sql` 193 → **195**. Tests run in Turkish (FakeBackend fixes the phone language; `testMaterialApp` for bare widget tests); `l10n_test.dart`: formatting, the resolution order, every Turkish key has an English one, and three English app tests. 617 tests pass. |
| 51b | English language: all remaining screens | `87a98ef` | Every screen outside Home / Auth / Profil moved to the ARB files (484 new keys, 652 in all): Gider Ekle, Geçmiş, expense detail, Tarama (Fiş tara, Fişi / Faturayı kontrol et, receipt detail and its sheets), Faturalar (bills, recurring, mark paid, undo), Bütçe, Kategoriler, Ortak Ev (groups, ledger, approvals, invite, pickers), Banka harcamaları (BankAlert, paste SMS, duplicate and save sheets), Rapor (UI only), Bildirimler (rows, sections, "5 min ago"), reminder settings, the notification permission dialogs and the splash tagline. Error mappers and validators (group, scan, report, bill / receipt drafts, reminder settings) use `currentL10n`. **Category names:** built-in categories get their label from the key (`ExpenseCategory.label`, `builtInCategoryLabel`); custom ones keep the typed name. `BillType.label`, `ExpenseSource.label`, `HistoryFilter`, `NotificationSection`, `PasteResult` read the language the same way (enum consts became getters). Counts use ICU plurals in English ("1 item" / "3 items"); Turkish keeps its suffixes (`trNumberSuffix`), English uses "12%" and ordinals ("the 5th"). **Not translated:** receipt item names, merchant / bank names, group names, notes, `sms_parser.dart`. **Rule:** amounts printed on receipts, bills and bank SMS are always read in the Turkish format (`parseTurkishAmount`, the SMS parser and the server's `amounts.ts` never look at the language); only display and typing follow it. The amount field shows "." or "," by language and accepts both keys. `notificationsProvider` watches the language so the rows are rebuilt. Dialogs and sheets read texts from their own context (`dialogContext.l10n`). System notifications, the AI report and the email templates are 51c. Tests: `l10n_test.dart` adds the Turkish-parsing rule in English (parser + bank SMS) and English smoke tests for Add expense, Budget limits and the empty Shared tab. 622 tests pass. |
| 51c | English language: notifications, AI report, emails | `4e2b2cd` | **Phone notifications:** the bill and rent reminders (`reminder_planner.dart`), the approvals notification and the three Android channel names (`local_notifications.dart`, now getters: Android renames a channel when the app posts to it again) use `currentL10n`. `reminderSyncProvider` watches `appLanguageProvider`, so switching the language schedules the reminders again in the new one. **Bank SMS with the app closed:** the background isolate has no providers, so `runBankSmsBackground` first sets `appLanguage` from the language saved on the phone (SharedPreferences), else the phone's own, the same order the app uses before the profile loads. The amount is still read as Turkish. **AI report (monthly-report):** the app sends `language` (`reportRequestBody`); the function accepts `"en"`, anything else is Turkish. The model gets the same numbers with English category and month names, and an English prompt (`reportPrompt`: "₺1,250", "12%"). The number check reads English numbers too (`numbersIn(text, language)`), so a recomputed number is still dropped. Saved reports have no language column: an old report stays in its language until "Yenile". **Emails:** `docs/email-auth-setup.md` has bilingual templates (Turkish first, a short English line, one code; both subjects bilingual), because Supabase sends one template to everyone and there is no profile language at sign-up. Tests: English re-plan (`notification_sync_test`), English bank notification (`bank_background_test`), the report request body (`l10n_test`); Deno: English numbers, `parseLanguage`, English labels and cleaning, `"en"` / `"de"` through the handler (not run here: Deno isn't installed on this machine). 625 Flutter tests pass. |

## Not done yet

### Ortak Ev (phase 3, tasks 22–28)
- **Shared rent, editing personal items:** personal recurring items still can't be edited or
  stopped in the app (shared ones can, by the group owner).
- **Shared rent, months nobody opened the app in** aren't recorded afterwards (same as personal
  items).
- **Known limitation, leaving a group:** its expenses are no longer visible to me (RLS: current
  members only), so earlier months' totals on Home, Geçmiş and Bütçe drop by my old shares. The
  group's bills disappear from Faturalar too.
- **No live updates:** another member's expense, payment or bill shows after pull to refresh on
  Ortak Ev, or when the screen or app is opened again (no Supabase Realtime).
- **Editing shared expenses:** not in the app (the database keeps a group expense's amount
  fixed). Deleting is in the app since task 37, for the payer only.
- **Shopping list** card on the group detail (optional requirement): left out.
- **Group settings:** renaming a group and a new invite code aren't in the app.

### Receipt scanning (next parts)
- All parts done (tasks 16–19, 26). Left: a phone test of the whole flow.
- Camera permission turned off for good: the screen explains where to turn it on; a button that opens Settings directly would need another package.
- **Known limitation, AI free tier:** Gemini's free tier may use the receipt photos to improve Google's products (database.md decision 12). Mitigation for production: switch to the paid tier (no code change).
- Merchant logos need the network: offline (or after a restart without network) the text badge shows.
- A receipt's photo in the Fiş detail shows only for its owner: the Storage policy is owner-folder only, so on another member's receipt (a shared expense) the photo is hidden.

### From the Bills task
- A group bill shows "Ortak · Kuzeykent Evi" and the split on the pay sheet, instead of the mockup's "Ortak (3 kişi)".
- Reminders: the in-app card (recurring items due tomorrow, task 29) and phone notifications (task 35) for bills and recurring items.
- Months the app wasn't opened in: their recurring expenses aren't created afterwards. A Supabase scheduled job should do this later.
- Editing or deleting bills.

### Earlier items still open
- **Backend:** auth, profile and switches, expenses, bills, rent, budget limits, receipts, groups, reports and bank transactions are on Supabase. Notifications are planned on the phone (no server push).
- **Auth:** Google sign-in only shows "Yakında". There are no deep links; email confirmation and password reset use a 6-digit code instead (task 48).
- **New accounts start with ₺0 income** (database default) until the user enters it on Profil.
- **Income:** income can be edited but is a single monthly amount, not separate entries, so History has no "Maaş" income row.
- **Receipt items:** the "6 ürün" count in History subtitles comes with receipt scanning.
- **Icons:** Material icons are used instead of the mockups' SVG icons (that would need `flutter_svg`).

### From the Budget and Profile tasks
- Profile photo, changing email or password.

### From the notifications task (35), known limits
- **No server push:** another member paying a group bill cancels my reminder only when my app
  next starts or comes back (it then fetches the bills). If I don't open the app, the reminder
  still arrives. Real push would need FCM and a server function.
- **Inexact time:** reminders come at about the chosen time; Android may delay them a few
  minutes (Doze).
- **Background work (task 40):** after the notification permission the app asks Android to ignore
  battery optimizations, and on Xiaomi/Samsung/Huawei/Oppo/Vivo/OnePlus shows one dialog that
  opens the maker's autostart screen. The vendor screens differ between OS versions; if none
  opens, the app's details page opens. Some phones may still delay reminders.
- **Alarm cap:** at most 60 reminders are scheduled (the nearest); the rest follow on the next app
  start or resume. With 14 days, every day and 3 times, one bill alone uses 45.
- **Bank SMS when the app is closed:** only a notification; the candidate is added when the app is
  opened (it reads the inbox). Bank *app* notifications (not SMS) are still not read.
- Recurring items: the next 2 months are scheduled; opening the app at least once a month keeps
  them going.

### From task 37 (delete / edit), known limits
- **Undo** ("Geri al") only after deleting a plain personal (manual / bank) expense. A deleted
  receipt (items, photo, the other side) or group expense (shares, balances) can't be undone.
- A receipt expense can't be edited (only deleted); a group expense can't be edited at all.
- A deleted bank expense's SMS isn't suggested again (the transaction stays `added`).
- **Same-day duplicates:** two identical purchases (same merchant and amount) on the same day
  from a bank whose SMS has no date become one suggestion; the second has to be added in Gider
  Ekle.

### From task 39 (custom categories, combined limits), known limits
- **The AI monthly report ignores combined limits for now:** only single-category limits are sent
  to the model (`monthly-report/db.ts`). Custom categories are still counted as "Diğer" there,
  and their names are never sent.
- AI scanning only picks built-in categories; the user moves items to a custom one by hand.
- Another group member's custom category shows as "Diğer" (RLS does not let me read it).
- "Kişisel verileri sıfırla" keeps custom categories (group rows may still use them).

### From task 40 (reminder settings), known limits
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` is restricted on Google Play to some app types; fine for
  the sideloaded APK.
- iOS: no background flow (notifications are Android only anyway).

### From task 44b (approval), known limits
- **No server push for approvals yet:** "Onay bekleyen N kayıt var" is a local notification shown
  when the app starts or comes back. Next step: real push (FCM + a server function on insert),
  so the other person hears about a new entry at once.
- A group expense can't be edited (only Sil), so "editing sends it back for approval" applies
  to Hesap defteri lines; a rejected expense is sent again with "Tekrar gönder" or deleted.
- When the payer deletes a receipt someone else entered, the receipt row and photo stay in the
  creator's folder (task 44a).

### From task 46 (security fixes), known limits
- **Shared rent counts without approval** (SEC-02, accepted): only the group owner can create it.
- Audit findings not done (status in [`docs/security-audit.md`](security-audit.md)): deferred
  SEC-06, 10, 22; partly fixed SEC-18 (`.env` still bundled as an asset), SEC-19 (unpunctuated
  greetings), SEC-20 points 1, 3, 4 and SEC-21 point 4. The app-side SEC-11, 12, 16 were fixed in
  `1c91a9a`.

### Before publishing
- **applicationId:** done. Android `applicationId` and `namespace` and the iOS bundle ID are `com.majedshahen.payim` (Kotlin files in `kotlin/com/majedshahen/payim/`). macOS/Linux/Windows runners still say `com.example` (not built).

## Database (run and verified)

[`docs/database.md`](database.md) describes the full Supabase schema for all 5 phases: 18 tables
(money as `bigint` kuruş), views for group balances and monthly category totals, DB functions
(`add_group_expense`, `join_group`…), a Mermaid ER diagram, Row Level Security rules in plain words,
the provider → table mapping and 13 accepted decisions (e.g. shared expenses need a group, equal split
with leftover kuruş to the payer, receipts with "Ben" and "Ortak" items become two expenses,
raw bank SMS never leaves the device).

`supabase/migrations/0001`–`0011` are all applied in Supabase (SQL Editor). 0001–0006 create every
table, the sign-up → profile trigger, functions and views, RLS, the private `receipts` bucket and
the 10 built-in categories; 0009 adds `mark_bill_paid` / `undo_bill_paid`; 0010 receipt scanning
(`save_receipt`, `receipt_scans`); 0011 the shared-house flows (below). `supabase/README.md`
explains the run order. `supabase/tests/rls_check.sql` runs 38 checks as test users A, B and C and
rolls back all test data: **38 / 38 passed** (18 November 2026).

**0012 (`0012_group_recurring.sql`, task 29): run. First `rls_check.sql` run: 69 / 73, all four
failures in the checks, not in 0012:**
- 44, 45 counted all of A's scans today, and the test account had 19 real scans. They now count
  only the difference the test makes.
- 49 and 66 called a function and read its new rows in the same SQL statement, which reads from a
  snapshot taken before the call, so the subquery found nothing (NULL). Fixed by calling the function
  first and reading in a second statement; 67 and 68 use the same fix.

Expected on the rerun: 73 / 73.

**0013 (`0013_item_category_budget.sql`, task 30): not run yet.** It only replaces the
`monthly_category_totals` view (safe to run again). With it, `rls_check.sql` has 77 checks:
**expected 77 / 77.**

**0014 (`0014_data_reset.sql`, task 31): not run yet.** Two new functions
(`reset_personal_data`, `reset_everything`); safe to run again. With it, `rls_check.sql` has 85
checks: **expected 85 / 85.**

**0015 (`0015_bill_scanning.sql`, task 32): run, and `scan-receipt` redeployed.** Adds `telefon`
to `bill_type` and `bills.company` / `period_month` / `image_path`; replaces `guard_bill_update`
and `reset_personal_data`. With it, `rls_check.sql` has 91 checks.

**0016 (`0016_ai_reports.sql`, task 33): not run yet.** `ai_insights.title`, the
`ai_report_runs` table, `claim_ai_report_run` and `save_ai_report` (safe to run again). With it,
`rls_check.sql` has 97 checks (the "RLS is on" check now expects 17 tables): **expected 97 / 97.**
The new `monthly-report` function must be deployed.

**0017 (`0017_bank_sms.sql`, task 34): not run yet.** Changes `bank_transactions` (unused until
now): drops `card_last4`, renames `message_hash` → `fingerprint`, adds `kind` and the
clean-merchant check; adds `save_bank_expense()`. Safe to run again. With it, `rls_check.sql` has
103 checks: **expected 103 / 103.** No function to deploy.

**0018 (`0018_expense_delete_ai_refund.sql`, task 37): not run yet.** Adds `delete_expense()`,
`ai_report_runs.refunded_at` and `refund_ai_report_run()`, and replaces `claim_ai_report_run` /
`save_ai_report` (safe to run again). With it, `rls_check.sql` has 117 checks: **expected
117 / 117.** Then redeploy `monthly-report` (it calls the refund).

**0011 (`0011_groups_app_flow.sql`, task 24): run, `rls_check.sql` 59 / 59 passed.** It changes six
things for the shared-house flows (see the task 24 row): 14 new checks for 0011, and the old leave
steps now settle first, because leaving needs a 0 balance.

Two earlier runs failed and were fixed:
- `0007_fix_rls_recursion.sql`: the expenses insert policy read `receipts`, whose read policy read
  `expenses` ("infinite recursion detected in policy"). Fixed with security definer helpers.
- `0008_fix_receipts_returning.sql`: `INSERT … RETURNING` applies the SELECT policy to the new
  row, so the receipts read policy now checks `user_id = auth.uid()` first.

Phone test passed (18 November 2026): a new account starts empty, an expense survives a restart,
rent is added once, and paying a bill then undoing it reverts both `paid_at` and the expense.

## Receipt scanning accuracy

Test set: 9 real receipts from 2024 (3 A101, 3 BİM, 3 ŞOK; one "ŞOK" photo is a Migros receipt), run
with `node supabase/tests/scan_accuracy.mjs` against the deployed function (Gemini 3.5 Flash-Lite,
free tier).

### Run 1, baseline (11 December 2026)

| Measure | Result |
|---|---|
| Read as ok | 7 / 9 (78%) |
| Items add up to the total | 5 / 7 (71%) |
| Date found | 0 / 9 |
| Average time | 3.5 s |

| Problem | Cause | Fix (deployed before run 2) |
|---|---|---|
| No date on all 9 | Not the model: `parseReceiptDate` threw away dates older than 2 years, and all 9 receipts are from 2024 (e.g. 25/09/2024, 11.04.2024) | The 2-year rule is removed; only years before 2000 and dates more than a day ahead are refused. The parser also accepts the time in the same field, a "TARİH:" label and ISO dates. 3 new tests |
| bim_2, sok_2: `model_failed` | `receipt_scans.error` = `api_503`: Gemini's free tier was overloaded, not a photo problem | The SDK's retry is switched on: up to 3 attempts for 408/429/5xx (~1 s, ~2 s apart), within the 40 s timeout |
| A101_3: ₺50 off | Two errors: "MANTI KAYS. ETLI" read as ₺49,90 instead of ₺89,90 (the photo is only 350×350 px), and a ₺90 Tukaş zeytin discount in the "Ürün İndirimleri" block after ARA TOP was missed. Items +₺40 short, discount ₺90 missed → ₺50 | The prompt now knows the "Ürün İndirimleri" block (→ that product's `item_discount`) and warns about look-alike digits. The 8/4 misread comes from the low resolution: the app's camera takes full-size photos, and the mismatch message on Tarama Sonucu catches the rest |
| A101_2: ₺0,40 off | "ŞEKER TOZ TORKU" read as ₺39,50 instead of ₺39,90 (crumpled paper). The line pairing was right, even though the prices look shifted one line up | Prompt: look-alike digits, pair products and prices in order. Left to the mismatch message if it happens again |
| sok_1: weight line as the item's printed name | The model paired "0.683 KG x 195,00 TL/KG" with the right product (Lezita bonfile, ₺134,16) but put the weight line in `raw_name`. On A101, ŞOK, BİM and Migros the weight line is printed directly ABOVE its product. Its `quantity_mismatch` warning was correct: 0.683 × 195,00 = ₺133,19, so the weight is really 0.688 | Prompt: weight / count lines are never names; they belong to the product on the next line (example from this receipt) |

### Run 2, after the fixes (11 December 2026)

| Measure | Run 1 | Run 2 |
|---|---|---|
| Read as ok | 7 / 9 (78%) | 9 / 9 (100%) |
| Date found | 0 / 9 | 8 / 9 |
| Items add up to the total | 5 / 7 (71%) | 6 / 9 (67%) |
| Average time | 3.5 s | 4.0 s |

Remaining mismatches, all photo quality:
- A101_3: ₺59,70 off, no date. The photo is only 350×350 px.
- A101_2: ₺0,40 off. Crumpled paper (Şeker toz ₺39,90 read as ₺39,50).
- sok_2: ₺2,25 off. A faded receipt from 2015.

The mismatch banner on Tarama Sonucu shows the difference so the user can correct the wrong line;
the app's camera takes full-size photos. No more prompt changes for now.

## Next step

Phase 3 (Ortak Ev) is done in the app. Its open items are listed under "Not done yet → Ortak Ev".
Phase 4 (bank SMS) has started with task 34; task 35 adds phone notifications.

000000. **Task 48:** follow [`docs/email-auth-setup.md`](email-auth-setup.md) in order: 1) custom
   SMTP (Resend or Gmail), 2) Confirm email on, OTP length 6, expiry 900 s, 3) the two Turkish
   templates, 4) run the read-only query and delete fake accounts by hand. Then build and install the
   APK and do the checks in its section 6.

00000000. **Task 51c:** no migration. In `supabase/functions/monthly-report` run `deno test`, then from the repo root
   `npx.cmd supabase@3.4.0 functions deploy monthly-report --use-api`. Paste the two bilingual templates from
   `docs/email-auth-setup.md` section 3 (Confirm signup, Reset password: subject and body). Build and install the APK.

0000000. **Task 51a (after 0027):** run `0028_profile_language.sql`, then `rls_check.sql` (expected
   **195 / 195**). Build and install the APK.

000000. **Task 50 (after 0026):** run `0027_approval_bill_id.sql` in the SQL editor, then
   `rls_check.sql` (expected **193 / 193**). Build and install the APK. Phone test below.

00000. **Task 46 (after 0025):** 1) run `0026_security_fixes.sql` in the SQL editor. 2) Right after
   it, from the repo root: `npx.cmd supabase@3.4.0 functions deploy scan-receipt --use-api` (until
   then the old function scans without counting toward the daily limit). 3) Run `rls_check.sql`
   (expected **192 / 192**). No new APK. Phone test: scan and save a receipt; pay a personal bill and
   undo it; pay a group bill you added → the others see it under "Onay bekleyenler"; tick a Hesap
   defteri line ✓; remove a member → the group shows a new invite code.

0000. Task 42 (after 0021): run 0022 in the SQL editor, then `rls_check.sql` (expected
   **151 / 151**; the "RLS is on" check now expects 19 tables). No function redeploy. Build and
   install the APK. Phone test with 2 accounts in one house: scan a receipt with an "Ortak kısım
   adı" and one "Kişi…" item → Ortak Ev shows "sana / senden" per member on both phones → tap a
   member → the Hesap defteri lists "BİM (name)" and the item line. Only the creditor can tick ✓;
   the balance drops and the line dims. "+ Satır ekle" (Ben ona borçluyum) appears on both phones.
   "Gruptan ayrıl" is still refused until the balance is 0.

000. Task 40 (after 0020): run 0021 in the SQL editor, then `rls_check.sql` (expected 142 / 142).
   No function redeploy. Build and install the APK. Phone test: Profil → turn "Son ödeme günü
   hatırlat" off and on → notification permission → Android's battery dialog → (Xiaomi, Samsung…)
   "Bildirimlerin zamanında gelmesi…" once → Aç opens the autostart screen. "Hatırlatma ayarları"
   → 10 gün önce, 2 günde bir, 09:00 + 20:00 → Kaydet → the summary shows it; reinstall → still
   there. Add a bill due in 2 days with a time 5 minutes ahead → the notification arrives.

00. Task 39 (after 0019): in this order, 1) run 0020 in the SQL editor, 2) redeploy from the repo
   root (db.ts reads the new budget tables; the AI report fails until this is done):
   `npx.cmd supabase@3.4.0 functions deploy monthly-report --use-api`, 3) run `rls_check.sql`
   (expected 136 / 136). Build and install the APK. Phone test: Profil → Kategoriler → create
   "Kırtasiye" (icon, color) → it appears as a chip in Gider Ekle / Yeni limit / fiş item / banka
   kaydet; "+ Yeni" in Gider Ekle creates one and selects it; Bütçe → Yeni limit → Market +
   Yeme-İçme, ₺3.000 → one card "Market + Yeme-İçme"; a new limit → tap Market → "Market zaten
   '…' limitinde" → Aç opens it; spend past 80 % → SnackBar names the limit; delete Kırtasiye
   with an expense → "Bu kategorideki 1 gider 'Diğer'e taşınacak." → the expense is under Diğer.
0. Task 37 (after 0016 and 0017 from items 2–3): run 0018 and `rls_check.sql` (expected
   117 / 117), then redeploy from the repo root:
   `npx.cmd supabase@3.4.0 functions deploy monthly-report --use-api`. Build and install the APK.
   Phone test: Geçmiş → tap a manual / bank expense → Düzenle (change the amount) → Home and
   Bütçe change; Sil → "Silindi · Geri al" → Geri al brings it back; delete a scanned receipt →
   its Fiş detail and photo are gone; with two accounts, B opens A's group expense → no Sil, A
   deletes it → "Grup bakiyeleri değişecek." → both balances change; a ₺25.000 expense →
   "Tutarı kontrol et"; leave the app open over midnight (or change the phone's date and come
   back) → Home / Rapor show the new day / month.

1. Task 35 (no new SQL, no deploy; the bank part needs 0017 from item 2 first): build and install the APK (`flutter build apk`). Phone test:
   Profil → "Son ödeme günü hatırlat" (turn off and on) → the explanation → allow; add a bill due
   in 3 days → a notification at about 10:00 that day ("… 3 gün sonra — ₺…"), and on the due day;
   restart the phone before 10:00 → it still comes; mark a bill paid → its notifications don't
   come; a rent item due tomorrow → "Kira yarın — ₺…" for the payer only. Close the app (swipe it
   away), send yourself the Ziraat example SMS → "Yeni banka harcaması · Kent Kart Isletme ₺105"
   → tap → Banka harcamaları shows it; a havale SMS → no notification. On a Xiaomi phone, check
   the Profil hint and allow autostart.
2. Run 0017 and `rls_check.sql` (expected 103 / 103). Build the APK (`flutter build apk`) and
   install it. Phone test: Profil → "Banka mesajlarını oku" → the explanation → allow → your
   Ziraat online-payment SMS appears in Banka harcamaları as "Online ödeme (onay kodu)" (Home
   shows "1 banka harcaması onay bekliyor"); Kaydet (Ulaşım suggested for Kent Kart) → in Geçmiş
   as "Banka"; the havale SMS never shows; deny the permission on another try → "SMS yapıştır"
   still works.
3. Run 0016 and `rls_check.sql` (expected 97 / 97), then deploy the new function from the repo
   root: `npx.cmd supabase@3.4.0 functions deploy monthly-report --use-api` (it uses the existing
   `GEMINI_API_KEY` secret; nothing new). Phone test: Rapor shows this month's donut, bars and
   categories; ‹ goes to last month and › stops at this month; "AI raporu oluştur" → 2–4 cards;
   leave and come back → the same cards without a new call; "Yenile" twice works (3 in total
   that day), the next "Yenile" shows "Bugün en fazla 3 rapor oluşturabilirsin. Yarın tekrar
   dene."; an empty month shows "Bu ay harcama yok" with the AI button disabled.
4. Bills (0015 and the redeploy are done): put a few bill photos in
   `supabase/tests/receipt-photos/bills/` (+ `expected.json`) and run
   `node supabase/tests/scan_accuracy.mjs`. Phone test: scan an electricity bill → Faturayı kontrol
   et → save → unpaid in Faturalar; scan it again → the duplicate warning; scan a receipt → still
   Tarama Sonucu.
5. If not done yet: run 0014 and `rls_check.sql`. Phone test of the reset buttons: button 1
   empties Home while a group still shows its expenses (and a shared receipt still opens for
   the other member); button 2 with a debt shows "Önce … hesaplaş"; after settling, button 2
   leaves every group and the other member sees you as left.
6. If not done yet: run 0013 and `rls_check.sql` and redeploy `scan-receipt`
   (`npx.cmd supabase@3.4.0 functions deploy scan-receipt --use-api` from the repo root). Phone
   test: scan a receipt with food and detergent → Bütçe shows Market and Temizlik separately,
   the discount under the larger one; change an item's category before saving; tap the receipt
   in Geçmiş → the Fiş detail.
7. If not done yet: phone-test shared rent (0012) with two
   accounts: the owner adds Kira (day = today) paid by B; B opens the app first → one expense paid
   by B, each Home counts its share; A opens it → no second expense; B can't edit; a reminder the
   day before for the payer only.
8. Phone test of the whole shared-house flow with two accounts: create and join, a shared
   expense, "Ödendi", a receipt with Ortak items, a group bill (pay, undo by the payer only),
   leaving with and without a balance.
9. Optional: **Gelirler** (incoming transfers as income). The parser already recognises incoming
   havale / EFT ("hesabınıza … aktarılmıştır") and ignores them; a later task could suggest them
   as income, the same way as purchases.
10. Optional: bank *app* notifications (needs a notification-listener service), and server push
   (FCM) so another member's payment cancels my reminder at once.

## Mutlaka test edilecek

Built and covered by automated tests, but **not yet fully tested on a real phone / the real
database**. Check each before the demo:

- **English (task 51a):** 0028 run; a fresh install on a phone set to English starts in English, a
  Turkish phone in Turkish; Profil › Dil › English switches Home, Auth texts and money (`₺1,234.56`)
  at once and survives a restart; signing in on a second phone takes the profile's language; the
  date picker follows the language.
- **English notifications, AI report and emails (task 51c):** monthly-report redeployed and the templates pasted. In English: a bill reminder and the rent reminder arrive in English ("Electricity bill is due in 3 days — ₺300"); switch to Türkçe and the next ones are Turkish. Close the app, get a bank SMS: "New bank expense" in English (and in Turkish after switching back; check the language survives a phone restart). Android Settings › Apps › Payım › Notifications shows the channel names in the chosen language after a notification. Rapor › "Yenile" in English gives English cards with `₺1,250` / `12%`; an old Turkish report stays Turkish until then. Sign up and "Şifremi unuttum": the email shows Turkish then English, with one code.
- **English, all screens (task 51b):** in English walk through Gider Ekle (type `1234.5` → `₺1,234.50`), a receipt scan (Check the receipt, item sheet, "Receipt saved · 3 items"), a bill scan, Faturalar, Bütçe, Kategoriler, Ortak Ev (ledger, approvals, invite), Banka harcamaları (paste a Turkish SMS: `1.234,56TL` is read as ₺1,234.56), Rapor and Bildirimler; nothing Turkish left except names the user typed or read from paper. Switch back to Türkçe: all Turkish again. Check long English texts on a small screen (no overflow).
- **Undo a self-paid group bill (task 50):** 0027 run; A adds and pays a group bill → in
  Faturalar it opens "Ödemeyi geri al?" while B / C haven't approved; B rejects → A's Ortak Ev
  card shows "Ödemeyi geri al" (no Sil); undo → the bill is unpaid, the card and the expense go,
  balances unchanged; once everyone approved, the paid bill is not tappable.
- **Resume after a kill (task 49):** a real receipt scan → Tarama Sonucu → Home → simulate MIUI
  with `adb shell am kill com.majedshahen.payim` → back via Recents: the same review, as scanned
  (edits are not kept, known limit). Back from it deletes the photo; Kaydet saves once. Also
  Faturayı kontrol et. Known limits: a task swiped away from Recents starts fresh (correct); a
  photo stays in Storage if the user never comes back to a killed review.
- **Email code (task 48):** after the SMTP setup, a code reaches an address outside the
  Supabase team (and not in spam); a wrong code shows the message; "Kodu tekrar gönder" after
  60 s and the old code fails; unconfirmed login → new code; Şifremi unuttum end to end, then
  the old password fails; killing the app on the "Yeni şifre" step (known limit: the next
  start is signed in, because the code already proved the email).

- **Approval (task 44b):** 0024 run, `rls_check.sql` 155 → 166; two accounts: A adds an Ortak
  expense → B sees "Onay bekleyenler", the red badge and (after reopening the app) the
  notification; before B answers nothing changes in balances, Home, Bütçe, Rapor; Onayla counts
  it; Reddet with a reason → A sees "Reddedildi" + reason, "Tekrar gönder"; a receipt A scanned
  with B as payer waits for B; B's ledger line waits for A, an edit sends it back; Öde and rent
  count at once; leaving / "Her şeyi sıfırla" refused while something is pending.

- **Delete / edit (task 37):** 0018 run; edit and delete a manual and a bank expense (Geri al);
  delete a receipt with only Ben items (photo gone in Storage) and one with Ortak items (the
  other member still opens the receipt with the Ortak items); B can't delete A's group
  expense; a paid bill and rent show their info text; the large-amount dialog on all four
  screens; a failed AI report (e.g. airplane mode in the middle) doesn't use one of the 3.
- **AI monthly report (task 33):** 0016 run, `rls_check.sql` 97 → now 103 with 0017;
  `monthly-report` deployed; "AI raporu oluştur" gives 2–4 Turkish cards whose numbers match the
  charts; reopening shows the same cards without a new call; the 4th generation in a day shows the
  limit message; an empty month disables the button.
- **Bank SMS (task 34):** a real Ziraat online-payment SMS from the inbox; one arriving while the
  app is open; one that arrived while the app was closed (appears after reopening); the
  permission allow / deny / "don't ask again" paths; "SMS yapıştır"; the duplicate sheet with a
  receipt of the same amount; an SMS from another bank (rules unverified).
- **Notifications (task 35):** a bill reminder 3 days before and on the due day at about 10:00;
  after a **phone restart**; a paid bill (by me, and by another member + reopening the app) sends
  nothing; rent only to the payer; the switch off → nothing; permission allow / deny / "don't ask
  again"; **a bank SMS with the app closed and swiped away** → notification with merchant and
  amount only (never the şifre) → tap opens Banka harcamaları; a tap from a cold start; **Xiaomi /
  MIUI** with and without autostart.
- **Bill scanning (task 32):** the accuracy script with real bills; the duplicate warning;
  switching receipt ↔ bill.
- **Reset buttons (task 31):** both buttons with a group that has a balance and without.
- **Shared rent (task 29):** two accounts, the payer opens first, no second expense.
- **The whole shared-house flow** with two accounts (join, shared expense, Ödendi, Ortak receipt
  items, group bill, leaving).
- **Notification center (task 45):** two accounts: B adds an expense → A's bell shows it → the
  row opens Ortak Ev with the card highlighted; A rejects → B sees "reddetti · reason"; ✓ paid →
  the debtor's row opens Hesap defteri; a bill inside the reminder window opens its pay sheet;
  rent tomorrow (payer only) → "Her ay otomatik"; a budget limit at 80 % / 100 % → that limit;
  opening Bildirimler on one phone clears the badge on the other after a resume. Limits: no server
  push yet (refreshes on open, pull and resume); bill / rent / budget rows are derived on the
  phone, so their "read" state follows their computed time.
