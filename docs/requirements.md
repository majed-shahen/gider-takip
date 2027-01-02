# Requirements — Payım

## Users
- Individuals tracking their own monthly spending.
- Students / roommates living together (dorm rooms, shared houses) who split costs.

## 1. Personal expenses
- **AI receipt scanner:** user photographs a receipt (BİM, ŞOK, any market).
  The app reads every line item, its price and the total, and assigns each item
  to a category (Market, Sebze-Meyve, Temizlik, Kişisel bakım, ...).
  User can review and correct items before saving.
- **Manual entry:** amount, category, date, note, "only me" or "shared house".
- **Bills:** water, electricity, natural gas, internet — amount + due date + paid status.
- **Recurring expenses:** rent entered once, added automatically every month.

## 2. Income and budget
- User enters monthly salary/income.
- Home screen shows: income, total spent, remaining this month.
- **Category limits:** a monthly limit per category, with warnings at 80% and when exceeded.

## 3. Bank message reading (Android only)
- Read bank SMS and/or bank app notifications, extract amount and merchant,
  add as an expense automatically.
- Only bank messages are processed; processing happens on the device.
- **Duplicate detection:** if a bank transaction matches a scanned receipt
  (same amount, merchant, close time), ask the user to merge instead of counting twice.
- *Task 34 decisions:* SMS only for now (no notifications); nothing is added automatically: the
  app suggests, the user saves or ignores; duplicate = same amount on the same day. Rules and
  privacy: `docs/bank-sms.md`.
- *Task 35 decisions:* a bank SMS that arrives while the app is closed shows a phone notification
  (merchant + amount only, never the şifre, balance, card or account numbers), parsed by the same
  Dart rules; tapping it opens Banka harcamaları. The bank switch controls it.

## 4. Shared house (groups)
- Create a group or join with an invite code.
- Members add shared expenses; the app computes who owes whom.
- **Item-level split:** after scanning a receipt, each item can be marked "mine" or "shared".
- **Settle up:** mark a debt as paid.
- Shared shopping list (optional).

## 5. Reports
- Monthly report: total, breakdown by category, comparison with last month.
- **AI insights:** short comments (e.g. "café spending up compared to last month"),
  end-of-month savings estimate.

## Optional (if time allows)
- Bill due-date reminders (notifications)
  - *Task 35 decisions:* phone notifications 3 days before and on the due day at 10:00 Turkey
    time; group bills to every current member; shared rent only to its payer, the day before
    (personal recurring items: the day before). Paid → cancelled; changed → rescheduled. The
    "Son ödeme günü hatırlat" switch (Profil and Faturalar) controls them; the in-app card stays.
  - *Task 40 decisions:* the timing is a setting ("Hatırlatma ayarları", saved on the profile):
    from 1–14 days before the due day, every 1–7 days, at 1–3 times of day; the due day always
    gets one. The defaults are the task 35 values (3 days before, 10:00).
- Price comparison of the same product across markets
- Web admin panel (postponed)

## Development phases
1. Foundation: auth, manual expense, income, rent, home screen
2. AI: receipt scanning and item categorization
3. Shared house: groups, balances, settle up, item split
4. Bank: SMS/notification reading, duplicate detection
5. Extras: reports, limits/alerts, then web panel
