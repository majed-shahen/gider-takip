# CLAUDE.md — Gider Takip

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
- `supabase/` Supabase (PostgreSQL) schema, migrations, edge functions — not created yet.
- `web/`      Admin web panel — postponed, do not create.
- `docs/`     Requirements, design references, reports.

## Stack
- Flutter (Dart), Material 3
- Backend: Supabase (auth + PostgreSQL + storage)
- State management: Riverpod
- Navigation: go_router
- UI language: Turkish. Code, comments and commit messages: English.

## Flutter code structure (inside mobile/lib)
- `core/theme/`     colors, text styles, ThemeData (from docs/design/design-system.md)
- `core/router/`    go_router config
- `core/widgets/`   shared widgets (buttons, cards, bottom nav, category chip)
- `features/<feature>/` one folder per feature: `presentation/` (screens, widgets),
  `data/` (repositories, models), `providers/`
  Features: auth, home, expenses, scan, bills, budget, groups, bank, report, profile

## Rules
- NEVER put API keys or secrets in code. Use `.env` (gitignored) via flutter_dotenv.
- Store and calculate money as integer kuruş (`int`, e.g. ₺183,40 = 18340). Never use
  `double` for money. Convert to TL only when displaying, with `formatKurus` in
  `core/utils/money_format.dart`.
- Never use hard-coded colors or font sizes in screens; always use the theme in `core/theme/`.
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
