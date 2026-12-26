# Email verification and password reset: Supabase setup (task 48)

The app confirms new accounts and resets passwords with a **6-digit code** that the user
types in. No links and no deep links are involved. This page lists everything to change in
the Supabase dashboard. Do the steps **in this order**: turning on "Confirm email" before
SMTP works locks new users out.

## 1. Why custom SMTP is needed first

Without custom SMTP, Supabase's built-in mailer has two limits:

- **It only sends to your organization's team members** (Organization → Team). Any other
  address gets `email_address_not_authorized`. Real users would never get a code (the app
  shows "Doğrulama e-postası gönderilemedi…").
- **It has a small, project-wide hourly cap** (currently 2 emails per hour, and it may change
  without notice) that is the same on every plan. When it is reached, Supabase answers
  `over_email_send_rate_limit` (the app shows "Çok fazla deneme yapıldı…").

There is also a per-user limit: one email per user every **60 s** ("Minimum interval per
user"). The app's "Kodu tekrar gönder" countdown is 60 s to match.

Both options below are free.

### Option A: Resend (recommended if you have a domain)
Free plan: 3,000 emails per month, 100 per day.

1. Create an account at resend.com.
2. **Domains → Add domain** (e.g. `payim.app`, or a subdomain such as `mail.yourdomain.com`).
   Add the DNS records it shows (SPF, DKIM, and optionally DMARC) at your domain registrar,
   then wait until the status is **Verified**.
   - Without a domain, Resend only lets you send from `onboarding@resend.dev` **to your own
     account email**. That's fine for a quick test, but not for other users.
3. **API Keys → Create API key** with "Sending access" permission. Copy it; you won't see it
   again. Never put it in the app or the repo.
4. In Supabase, go to **Authentication → Emails → SMTP Settings**, turn on **Enable custom
   SMTP** and enter:

   | Field | Value |
   |---|---|
   | Sender email | `no-reply@<your verified domain>` |
   | Sender name | `Payım` |
   | Host | `smtp.resend.com` |
   | Port | `465` |
   | Username | `resend` |
   | Password | the API key |

5. Click Save.

### Option B: Gmail (no domain needed)
Gmail allows about 500 emails per day. That's enough for the demo, but mail from a gmail.com
address sent through an app lands in spam more often.

1. Google Account → **Security** → turn on **2-Step Verification** (required for the next
   step).
2. Google Account → Security → **App passwords** (or search "App passwords"). Create one
   named "Payım Supabase" and copy the 16-character password.
3. In Supabase, go to **Authentication → Emails → SMTP Settings**, turn on **Enable custom
   SMTP** and enter:

   | Field | Value |
   |---|---|
   | Sender email | your Gmail address (it must be the same account) |
   | Sender name | `Payım` |
   | Host | `smtp.gmail.com` |
   | Port | `465` |
   | Username | your Gmail address |
   | Password | the App Password (not your Google password) |

4. Click Save.

### After either option
- **Authentication → Rate Limits → "Rate limit for sending emails"**: it becomes 30 per hour
  when custom SMTP is turned on. For a small project 30–100 is fine; don't go higher than
  what your provider allows per day.
- Test it: from the app, sign up with an address **outside** your Supabase team. If no email
  arrives, check **Authentication → Logs** (look for `smtp` errors) and your spam folder.

## 2. Email provider settings
Go to **Authentication → Sign In / Providers → Email**:

| Setting | Value | Why |
|---|---|---|
| Enable Email provider | on | unchanged |
| **Confirm email** | **on** | No session until the code is entered, so a fake email can't be used. |
| Secure email change | on (default) | Unchanged. |
| **Email OTP Expiration** | **900** (seconds = 15 min) | Matches the template text. The default is 3600. |
| **Email OTP Length** | **6** | The app's code field accepts exactly 6 digits. |

Click Save.

## 3. Email templates (Turkish + English, code only)
Go to **Authentication → Emails → Templates**. Change only these two templates:

- **Confirm signup** (used by sign-up and "Kodu tekrar gönder")
- **Reset password** (used by Şifremi unuttum)

Use only `{{ .Token }}`. Don't use `{{ .ConfirmationURL }}`: then there is no link at all,
and a code can't be "clicked" by link scanners.

**Two languages in one email (task 51c).** The app is in Turkish or English, but Supabase sends
the same template to everyone, and at sign-up there is no profile language yet. So each email
has the Turkish text first and a short English line under it, with one code in the middle.
The subject has both too. Only the texts are new; the code, its length and the 15 minutes
are unchanged.

### Confirm signup
**Subject:** `Payım doğrulama kodun / Your verification code: {{ .Token }}`

**Body (HTML):**
```html
<div style="font-family:Inter,Arial,sans-serif;background:#F6F7F5;padding:32px 16px">
  <div style="max-width:440px;margin:0 auto;background:#FFFFFF;border-radius:16px;padding:32px 28px">
    <div style="font-size:24px;font-weight:700;color:#0E7A5F;margin-bottom:24px">Payım</div>
    <div style="font-size:18px;font-weight:600;color:#12201B;margin-bottom:8px">E-postanı doğrula</div>
    <div style="font-size:15px;line-height:22px;color:#5B6B65;margin-bottom:4px">
      Hesabını açmak için bu kodu uygulamaya gir:
    </div>
    <div style="font-size:13px;line-height:20px;color:#8A9893;margin-bottom:24px">
      Verify your email: enter this code in the app to open your account.
    </div>
    <div style="font-size:32px;font-weight:700;letter-spacing:8px;color:#0A5C47;background:#E3F2EC;border-radius:12px;padding:16px;text-align:center">
      {{ .Token }}
    </div>
    <div style="font-size:13px;line-height:20px;color:#5B6B65;margin-top:24px">
      Kod 15 dakika geçerlidir. Bu isteği sen yapmadıysan bu e-postayı yok sayabilirsin.
    </div>
    <div style="font-size:13px;line-height:20px;color:#8A9893;margin-top:8px">
      The code is valid for 15 minutes. If you didn't ask for it, you can ignore this email.
    </div>
  </div>
</div>
```

### Reset password
**Subject:** `Payım şifre sıfırlama kodun / Your password reset code: {{ .Token }}`

**Body (HTML):**
```html
<div style="font-family:Inter,Arial,sans-serif;background:#F6F7F5;padding:32px 16px">
  <div style="max-width:440px;margin:0 auto;background:#FFFFFF;border-radius:16px;padding:32px 28px">
    <div style="font-size:24px;font-weight:700;color:#0E7A5F;margin-bottom:24px">Payım</div>
    <div style="font-size:18px;font-weight:600;color:#12201B;margin-bottom:8px">Şifreni sıfırla</div>
    <div style="font-size:15px;line-height:22px;color:#5B6B65;margin-bottom:4px">
      Yeni şifre belirlemek için bu kodu uygulamaya gir:
    </div>
    <div style="font-size:13px;line-height:20px;color:#8A9893;margin-bottom:24px">
      Reset your password: enter this code in the app to set a new password.
    </div>
    <div style="font-size:32px;font-weight:700;letter-spacing:8px;color:#0A5C47;background:#E3F2EC;border-radius:12px;padding:16px;text-align:center">
      {{ .Token }}
    </div>
    <div style="font-size:13px;line-height:20px;color:#5B6B65;margin-top:24px">
      Kod 15 dakika geçerlidir. Bu isteği sen yapmadıysan bu e-postayı yok sayabilirsin.
    </div>
    <div style="font-size:13px;line-height:20px;color:#8A9893;margin-top:8px">
      The code is valid for 15 minutes. If you didn't ask for it, you can ignore this email.
    </div>
  </div>
</div>
```

Click Save on each template. Change templates rarely: mail providers treat frequent changes
as suspicious.

## 4. Redirect URLs / Site URL
**Nothing to change.** The app never opens a link from an email. The Site URL and Redirect
URLs are only used by `{{ .ConfirmationURL }}`, which the templates no longer contain.

## 5. Existing accounts
- **Accounts created while "Confirm email" was off** were **confirmed automatically**
  (Supabase sets `email_confirmed_at` at sign-up). Turning the setting on does **not** undo
  that, so they keep signing in normally and never see the code screen. This includes your
  friend's fake-email account.
- **Accounts with `email_confirmed_at` empty** (signed up while confirmation was on, before
  the code was entered) can't sign in. On their next login the app sends a new code and opens
  "E-postanı doğrula".
- No data changes and no migration are needed.

Read-only query to list them (SQL editor). It changes nothing:
```sql
select id,
       email,
       created_at,
       email_confirmed_at,
       confirmation_sent_at,
       last_sign_in_at,
       case
         when email_confirmed_at is null then 'unverified: gets the code screen at login'
         when confirmation_sent_at is null then 'auto-confirmed: never proved the email'
         else 'verified'
       end as status
from auth.users
where email_confirmed_at is null
   or confirmation_sent_at is null
order by created_at;
```
"auto-confirmed" means Supabase never sent this account a confirmation email, which only
happens while "Confirm email" is off. Look through that list for addresses that are clearly
fake.

To remove a fake account: **Authentication → Users → the user → Delete user**. Its profile is
removed with it (`on delete cascade`). If the delete is refused, another table still points to
the account (e.g. a group). Look at that first; don't force it.

## 6. Check after setup
1. Sign up with a real address → a "Payım doğrulama kodun / Your verification code" email
   arrives within a minute (Turkish text, then the English line) →
   type the code → Home.
2. Type a wrong code → "Kod hatalı ya da süresi dolmuş…".
3. Wait 60 s → "Kodu tekrar gönder" → a new email arrives. The old code no longer works.
4. Sign up, close the app, then log in with that email → a new code arrives → the code
   screen opens.
5. Giriş → "Şifremi unuttum" → the code → a new password → Home. Signing out and in with the
   old password fails.
