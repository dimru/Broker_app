# Gate 2 · Identity & OTP — status

Date: 2026-12-05 · HEAD `811c78f` → this commit · live project `qgvbuhmxbcbetymhwyyf`

## What is VERIFIED (ran, observed, reproducible)

| Claim | Evidence |
|---|---|
| A signup creates a profile | Live DB: `auth.users` insert → `public.users` row, same transaction. Observed on the real project. |
| Phone normalization | `0911223344` → `+251911223344`; `0711…`, `+251 91…`, `251911…` all normalize; `+14155550123` → NULL. 6 assertions. |
| Unconfirmed ≠ verified | Signup row starts `kyc_status='unverified'`; setting `phone_confirmed_at` flips it to `phone_verified`. Observed end-to-end on the live DB. |
| Diaspora/reviewer numbers allowed | `+14155550123` gets a profile with `phone IS NULL`, not a fake `+251`. |
| Customers cannot self-promote | `roles`, `kyc_status`, `phone`, `trust_score` writes by a client JWT all raise `42501`. 4 assertions. |
| Staff/system writes still work | Promotion and kyc advancement succeed without a client JWT. |
| Signup metadata is ignored | `name` stays NULL, `roles` stays `{}` — nothing from `raw_user_meta_data`. |
| The SMS endpoint is closed | `401` with no auth header, `401` with a wrong secret, `405` on GET, on the live deployment. |
| `is_staff()` bug fixed | Was `authenticated`-inaccessible; now granted, with a mutation test that turns the gate red when reverted. |
| Cascade delete | Deleting the auth user removed the profile (`on delete cascade`). |

Totals: **98 pgTAP + 8 RLS + 25 privilege = 131 assertions**, all green locally; CI green 4/4.

## What is BUILT but NOT yet proven (and why)

1. **Real SMS delivery.** No Africa's Talking account exists, so no message has ever
   been sent. The function refuses every caller until `SMS_HOOK_SECRET` **and**
   `AT_API_KEY`/`AT_USERNAME` are set. Set them with:
   ```
   supabase secrets set SMS_HOOK_SECRET=… AT_API_KEY=… AT_USERNAME=… AT_SENDER_ID=…
   ```
   and give the same secret to the auth hook (`hook_send_sms_secrets`).
2. **The hook is registered but disabled on the live project.** `hook_send_sms_enabled`
   is `false` because the management connector cannot set hook secrets. Until the CLI
   step above is run, Supabase still routes OTPs to its built-in SMS provider — which
   has **no credentials configured** (`sms_provider: null`), so **phone OTP cannot
   currently deliver a code in production.** This is the one open Gate 2 blocker.
3. **A real `signInWithOtp` round trip.** Not attempted: it would send an SMS (cost,
   and no provider) and the test phone number would need to be real.

## Two risks flagged, not solved

- **`sms_otp_exp = 60 s`.** Codes expire in one minute. On a 2G connection with
  Ethio Telecom that will strand users. It is *not* settable through the management
  API — someone must change it in Dashboard → Auth → Providers → Phone. Recommend
  300 s. The SMS copy deliberately states no expiry so it cannot contradict this.
- **No SMS sender ID yet.** Africa's Talking requires an alphanumeric sender
  approved against a business licence (doc 05 §1 lead-time table). Without it,
  messages send from a shared shortcode — worse trust signal for an app whose whole
  proposition is verification.

## Deliberate non-goals this gate
Email login exists (Supabase default) and is left enabled for diaspora web users, but
no UI consumes it yet. No test-OTP bypass for store reviewers (doc 05 §8 requires one
before submission; it needs a decision on which numbers are allowlisted).
