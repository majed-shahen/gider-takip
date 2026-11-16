# Progress

Last updated: 16 November 2026

## Done (tasks 1–8)

All screens follow `docs/design/`. Money is stored as integer kuruş everywhere.
`flutter analyze` reports no issues and all 92 tests pass.

| # | Task | Commit | What it includes |
|---|---|---|---|
| 1 | Foundation | `7ef6c33` | Theme from design-system.md (`AppColors`, `AppTextStyles`, `AppSpacing`, `ThemeData`). go_router with all routes, plus the shared bottom nav with the raised "+" button. Packages: google_fonts, flutter_riverpod, go_router. |
| 2 | Home (Ana Sayfa) | `3bbab22` | Greeting, balance card, 3 quick actions and "Son harcamalar". Shared widgets: `IconTile`, `ExpenseListTile`, `SectionHeader`, `UserAvatar`. Screens use `SafeArea` with 16px top padding. |
| 3 | Add Expense (Gider Ekle) | `902f8b3` | Amount input in Turkish lira, category chips, date picker (Turkish, via `flutter_localizations`), note, "Sadece bana / Ortak ev". `Expense` model and `ExpenseCategory` enum. `expensesProvider` holds expenses in memory and Home reads from it. Shared widgets: `CategoryChip`, `SegmentedToggle`, `AppIconButton`. |
| 4 | History (Geçmiş) | `9ffa4f8` | Month total, search that handles Turkish letters (`trLower`), filter chips (Tümü / Market / Fatura / Banka / Ortak), and expenses grouped by day (Bugün / Dün / date). The filtering and grouping are pure functions with unit tests. |
| 5 | Onboarding + Login + Register | `77028fd` | 3-slide onboarding with a dot indicator. Login and Register validate input and show Turkish errors, and the password field has a show/hide toggle. `authProvider` signs in with a fake method. A router guard keeps signed-out users on these screens, and the app now starts at `/onboarding`. |
| 6 | Bills (Faturalar) | `95d50fd` | Bills show their status (Ödendi / X gün kaldı / Gecikti). Rent repeats every month, and this month's expense is created automatically without duplicates. "Ödendi olarak işaretle" adds one expense, and "Geri al" (undo) removes it again. The "+" sheet adds a bill or a recurring expense. The reminder toggle saves its on/off state only. |
| 7 | Budget (Bütçe limitleri) | `eac1958` | A monthly limit per category, with spending calculated from `expensesProvider`. Bars and captions for ok, warning (80%) and exceeded, plus a warning banner for the category closest to its limit. A sheet to add, edit or delete limits. After saving an expense, Home shows a SnackBar when that category reaches 80% or goes over its limit. The limit calculations are pure functions with tests. |
| 8 | Profile (Profil) | — | User card with name editing. Monthly income is editable, and Home's balance card updates right away. Links to Budget and Bills. The "Banka mesajlarını oku" switch saves its on/off state only (default off). "Çıkış yap" asks for confirmation. Every data provider watches the current sign-in session (`userSessionProvider`), so all data resets on sign-out or when another user signs in. Editing the name doesn't reset it. |

## Not done yet

### From the Bills task
- "Ortak (3 kişi)": the number of people in the house needs the groups feature, so it shows only "Ortak" for now.
- Reminder notifications: the "Son ödeme günü hatırlat" switch saves its state but sends nothing.
- Months the app wasn't opened in: their recurring expenses aren't created afterwards. A Supabase scheduled job should do this later.
- Editing or deleting bills.
- While the app stays open, a recurring expense that becomes due is only created at the next start or when another recurring item is added.

### Earlier items still open
- **Backend:** all data is in memory and resets on restart. Supabase (auth, database, storage) isn't connected yet.
- **Auth:** sign-in is fake and accepts any valid email/password. Google sign-in and "Şifremi unuttum" only show "Yakında".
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

## Next step: Receipt scanning (Fiş Tarama)

Phase 2 of the requirements (§1, "AI receipt scanning"). Build `docs/design/screens/Scan.dc.html` and
`ScanResult.dc.html` in `features/scan/`:
- Camera screen for taking a photo of the receipt. This needs a camera package, which must be approved before it is added (CLAUDE.md rule).
- Result screen: the items read from the receipt, with a category for each and a "mine / shared" choice per item (the compact `SegmentedToggle` style).
- Saving adds the expense to `expensesProvider`.
- Decide where the AI reading runs (on the device or in a Supabase edge function) before building it. API keys go in `.env` only.
