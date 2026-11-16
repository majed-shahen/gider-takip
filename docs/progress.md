# Progress

Last updated: 16 November 2026

## Done today (tasks 1–6)

All screens follow `docs/design/`. Money is stored as integer kuruş everywhere.
`flutter analyze` reports no issues and all 64 tests pass.

| # | Task | Commit | What it includes |
|---|---|---|---|
| 1 | Foundation | `7ef6c33` | Theme from design-system.md (`AppColors`, `AppTextStyles`, `AppSpacing`, `ThemeData`). go_router with all routes, plus the shared bottom nav with the raised "+" button. Packages: google_fonts, flutter_riverpod, go_router. |
| 2 | Home (Ana Sayfa) | `3bbab22` | Greeting, balance card, 3 quick actions and "Son harcamalar". Shared widgets: `IconTile`, `ExpenseListTile`, `SectionHeader`, `UserAvatar`. Screens use `SafeArea` with 16px top padding. |
| 3 | Add Expense (Gider Ekle) | `902f8b3` | Amount input in Turkish lira, category chips, date picker (Turkish, via `flutter_localizations`), note, "Sadece bana / Ortak ev". `Expense` model and `ExpenseCategory` enum. `expensesProvider` holds expenses in memory and Home reads from it. Shared widgets: `CategoryChip`, `SegmentedToggle`, `AppIconButton`. |
| 4 | History (Geçmiş) | `9ffa4f8` | Month total, search that handles Turkish letters (`trLower`), filter chips (Tümü / Market / Fatura / Banka / Ortak), and expenses grouped by day (Bugün / Dün / date). The filtering and grouping are pure functions with unit tests. |
| 5 | Onboarding + Login + Register | `77028fd` | 3-slide onboarding with a dot indicator. Login and Register validate input and show Turkish errors, and the password field has a show/hide toggle. `authProvider` signs in with a fake method. A router guard keeps signed-out users on these screens, and the app now starts at `/onboarding`. |
| 6 | Bills (Faturalar) | `95d50fd` | Bills show their status (Ödendi / X gün kaldı / Gecikti). Rent repeats every month, and this month's expense is created automatically without duplicates. "Ödendi olarak işaretle" adds one expense, and "Geri al" (undo) removes it again. The "+" sheet adds a bill or a recurring expense. The reminder toggle saves its on/off state only. |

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
- **Income:** monthly income is fixed at ₺22.000, so History has no "Maaş" income row.
- **Categories:** custom categories ("+ Yeni" on Gider Ekle) are disabled.
- **Receipt items:** the "6 ürün" count in History subtitles comes with receipt scanning.
- **Icons:** Material icons are used instead of the mockups' SVG icons (that would need `flutter_svg`).
- **Placeholder screens:** Scan, ScanResult, Budget, Groups, GroupDetail, BankAlert, Report and Profile still show a placeholder.

## Next step: Budget screen (Bütçe Limitleri)

Build `docs/design/screens/Budget.dc.html` in `features/budget/`:
- A monthly limit per category. Spending for each category is calculated from `expensesProvider`.
- A warning at 80% of the limit and when the limit is passed (requirements §1, "Category limits"), using the warning and danger colors.
- The limit and percentage calculations as pure functions with unit tests, following the same pattern as Bills.
