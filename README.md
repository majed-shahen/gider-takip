# Payım

Yapay zeka destekli gider takip ve ortak bütçe yönetim sistemi (Flutter + Supabase).

## Setup

1. **Database:** run the migrations in `supabase/migrations/` in order — see
   [supabase/README.md](supabase/README.md).
2. **App config:** copy `mobile/.env.example` to `mobile/.env` and fill in, from the Supabase
   dashboard (Project Settings → API Keys / Data API):
   - `SUPABASE_URL` — e.g. `https://xxxx.supabase.co`
   - `SUPABASE_PUBLISHABLE_KEY` — the **publishable** key (`sb_publishable_…`).
   - `BRANDFETCH_CLIENT_ID` (optional) — the public Brandfetch Logo API Client ID for merchant
     logos (not an API key). Leave it empty to show text badges only.

   Never put the secret / service_role key in the app: it skips Row Level Security. The app
   refuses to start with one. `mobile/.env` is gitignored; the build needs it to exist.
3. **Email confirmation:** with "Confirm email" on, sign-up sends a **6-digit code** (no link).
   The user types it on "E-postanı doğrula"; "Şifremi unuttum" works the same way. Custom SMTP,
   the OTP length (6), the expiry and the bilingual email templates are set up as in
   [docs/email-auth-setup.md](docs/email-auth-setup.md). To skip confirmation while developing:
   Authentication → Sign In / Providers → Email → turn off "Confirm email".
4. Run the app from `mobile/`: `flutter pub get`, then `flutter run`.

Tests (`flutter test`) run offline with fake backends and don't need `.env` values.
