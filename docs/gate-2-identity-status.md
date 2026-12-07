# Gate 2 · Identity & OTP — status

Date: 2026-12-05 · HEAD `d314065` (ADR 0004 accepted; send_sms hook on Standard Webhooks) · live project `qgvbuhmxbcbetymhwyyf`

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
| The SMS endpoint is closed | `401` unsigned, `401` tampered body, `401` signed with a foreign secret, `405` on GET — live, on v11. |
| The SMS endpoint accepts genuine hooks | Correctly signed request → `502 sms_not_configured` (signature accepted; refused only at provider step, nothing sent). Live, on v11. |
| `is_staff()` bug fixed | Was `authenticated`-inaccessible; now granted, with a mutation test that turns the gate red when reverted. |
| Cascade delete | Deleting the auth user removed the profile (`on delete cascade`). |

Totals: **98 pgTAP + 8 RLS + 25 privilege = 131 assertions**, all green locally; CI green 4/4.

## What is BUILT but NOT yet proven (and why)

1. **Real SMS delivery.** Provider chosen: **SMSHub** (ADR 0004, accepted). No SMS has
   yet been sent — `SMSHUB_API_KEY` is not set, so the function authenticates the hook
   and then returns `502 sms_not_configured`. Once the owner supplies the account key:
   ```
   supabase secrets set SMSHUB_API_KEY=sk_live_…   # plus the hook secret the auth hook holds
   ```
   `SMS_PROVIDER` defaults to `smshub`; `africastalking` remains selectable as fallback.
   The hook secret is `SMS_HOOK_SECRETS` (pipe-delimited `v1,whsec_…`, supports rotation);
   the legacy `SMS_HOOK_SECRET` name is still read. The deployed secret must be the **same
   string** the auth hook signs with — a mismatch is indistinguishable from a wrong password.
2. **The hook must be enabled with the matching secret.** The management connector can
   store `SMS_HOOK_SECRETS` (done, then the throwaway test value was deleted); it cannot
   flip `hook_send_sms_enabled`, which requires the CLI/dashboard step. Until the hook is
   enabled **with the production secret**, Supabase routes OTPs to its built-in SMS
   provider — which has **no credentials configured** — so **phone OTP cannot currently
   deliver a code in production.** This remains the one open Gate 2 blocker.
   Exactly what the owner runs (nothing else is missing):
   ```
   supabase secrets set SMSHUB_API_KEY=sk_live_… SMS_HOOK_SECRETS='v1,whsec_…'
   # then in Dashboard → Auth → Hooks → Send SMS: URL = .../functions/v1/send-sms,
   # secret = the same v1,whsec_… value, enabled = on
   supabase functions deploy send-sms --no-verify-jwt
   ```
   The same `SMS_HOOK_SECRETS` value must appear in both places — the function compares
   what the hook signed against what it holds; a mismatch 401s exactly like a wrong password.
3. **A real `signInWithOtp` round trip.** Not attempted: it would send an SMS (cost,
   and no provider) and the test phone number would need to be real.

## Two risks flagged, not solved

- **`sms_otp_exp = 60 s` — accepted risk (owner decision, 2026-12-05).** Codes expire in
  one minute and stay that way. The mitigation is the copy: the SMS deliberately states no
  expiry, so a user is never told something false; if a code lapses they request another.
  Cost of the decision: some users on slow 2G will need two codes. Watch the
  request-vs-verify ratio after launch — if it is bad, this is the first dial to turn.
- **Sender ID depends on the provider.** SMSHub sends from a shared sender name (no
  business licence needed) for launch; a custom 11-char signature costs ETB 400 one-time.
  Africa's Talking still requires licence-backed registration, and Ethio Telecom has
  blocked unregistered sender IDs since 8 Oct 2026. The shared-sender compromise is the
  price of launching before the licence exists; revisit at licence time.

## Deliberate non-goals this gate
Email login exists (Supabase default) and is left enabled for diaspora web users, but
no UI consumes it yet. No test-OTP bypass for store reviewers (doc 05 §8 requires one
before submission; it needs a decision on which numbers are allowlisted).
