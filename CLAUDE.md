# CLAUDE.md — Payım

## Project
Graduation project (Kastamonu Üniversitesi, Bilgisayar Mühendisliği):
**"Yapay Zeka Destekli Otomatik Gider Takip ve Ortak Bütçe Yönetim Sistemi"**
A mobile app that tracks personal expenses automatically (AI receipt scanning,
bank SMS/notification reading) and splits shared household costs between
roommates (students in dorms / shared houses).

Full feature list: `docs/requirements.md` — read it before starting a new feature.
Design (colors, fonts, every screen): `docs/design/` — follow it exactly.

## Repository layout
- `mobile/`   Flutter app (Android first). All app code lives here.
- `supabase/` Supabase (PostgreSQL): migrations `0001`–`0028` (run in order in the SQL Editor),
  Edge Functions `scan-receipt` and `monthly-report` (Deno, Gemini), tests (`rls_check.sql`,
  `scan_accuracy.mjs`). See `supabase/README.md`.
- `web/`      Admin web panel — postponed, do not create.
- `docs/`     Requirements, design references, reports.

## Stack
- Flutter (Dart), Material 3
- Backend: Supabase (auth + PostgreSQL + storage + Edge Functions). The AI (Gemini) is called only
  from the Edge Functions; its key lives in the function secrets, never in the app.
- State management: Riverpod
- Navigation: go_router
- UI language: Turkish (main) and English, through gen-l10n (`lib/l10n/app_tr.arb` is the source,
  `app_en.arb`). Code, comments and commit messages: English.

## Flutter code structure (inside mobile/lib)
- `core/theme/`     colors, text styles, ThemeData (from docs/design/design-system.md)
- `core/router/`    go_router config
- `core/widgets/`   shared widgets (buttons, cards, bottom nav, category chip)
- `core/l10n/`      app language, `context.l10n` / `currentL10n`
- `core/models/`, `core/utils/`, `core/providers/`, `core/config/`, `core/errors/`, `core/data/`
  shared models, formatting (money, dates), the day provider, config, error messages
- `features/<feature>/` one folder per feature: `presentation/` (screens, widgets),
  `data/` (repositories, models), `providers/`
  Features: auth, home, expenses, scan, bills, budget, categories, groups, bank, report,
  notifications, profile, splash

## Rules
- NEVER put API keys or secrets in code. Use `.env` (gitignored) via flutter_dotenv.
- Store and calculate money as integer kuruş (`int`, e.g. ₺183,40 = 18340). Never use
  `double` for money. Convert to TL only when displaying, with `formatKurus` in
  `core/utils/money_format.dart`.
- Never use hard-coded colors or font sizes in screens; always use the theme in `core/theme/`.
- Never hard-code UI text: add a key to both ARB files and use `context.l10n` (or `currentL10n`
  where there is no context).
- Reuse shared widgets from `core/widgets/` instead of duplicating UI.
- Make small, focused changes. One feature or screen per task.
- Before a big change, propose a plan and wait for approval.
- After changes, run `flutter analyze` and fix all issues.
- Explain briefly what you changed and why (the developer must understand and defend every line).
- Do not add new packages without asking first.

## Commands (run from mobile/)
- `flutter pub get` — install packages
- `flutter analyze` — static checks
- `flutter run` — run on emulator/device
- `flutter test` — tests
