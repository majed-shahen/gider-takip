# Payım

Yapay zeka destekli gider takip ve ortak bütçe yönetim sistemi (Flutter + Supabase).

## Setup

1. **Database:** run the migrations in `supabase/migrations/` in order — see
   [supabase/README.md](supabase/README.md).
2. **App config:** copy `mobile/.env.example` to `mobile/.env` and fill in, from the Supabase
   dashboard (Project Settings → API Keys / Data API):
   - `SUPABASE_URL` — e.g. `https://xxxx.supabase.co`
   - `SUPABASE_PUBLISHABLE_KEY` — the **publishable** key (`sb_publishable_…`).

   Never put the secret / service_role key in the app: it skips Row Level Security. The app
   refuses to start with one. `mobile/.env` is gitignored; the build needs it to exist.
3. **Email confirmation (optional, development):** with "Confirm email" on (Supabase default),
   a new account must click the link in the email before signing in; the app tells the user so.
   To skip that while developing: Authentication → Sign In / Providers → Email → turn off
   "Confirm email".
4. Run the app from `mobile/`: `flutter pub get`, then `flutter run`.

Tests (`flutter test`) run offline with fake auth/profile backends and don't need `.env` values.
