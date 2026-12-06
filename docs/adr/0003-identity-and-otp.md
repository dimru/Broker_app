# ADR 0003 · Identity: OTP signup, profile provisioning, and who may claim a phone

**Status:** accepted (Gate 2) · **Related:** doc 02 §5 (auth: phone OTP), doc 04 §14 (Africa's Talking SMS), §4.2, I-* invariants.

## Context
Doc 02 puts **phone OTP** at the centre of trust: "anyone with a verified phone" may post at Tier B,
and phone ownership is the first rung of the KYC ladder (`kyc_status`). Three facts shape the design:

1. Supabase creates the `auth.users` row at **OTP request** time, with `phone_confirmed_at` NULL.
   It becomes non-null only when the code is entered.
2. `public.users` is a profile mirror with `phone text not null unique check (^\+251[79]…)`.
   Before this ADR **nothing created that row** — every real signup would have authenticated and
   then had no profile, so no listing could ever be owned. The test fixtures hid this by inserting
   both rows by hand.
3. Two legitimate populations do not have `+251` mobiles: the **diaspora** persona (P3 Hanna, US
   number) and **app-store reviewers** (doc 05 §8 requires a test-OTP bypass for Apple review).

## Decision

**Provisioning.** An `after insert` trigger on `auth.users` creates the `public.users` row in the
same transaction. It is SECURITY DEFINER with `search_path = ''`, owned by the migration role.

**Phone is nullable in the profile; verified phone is canonical.** `phone` keeps its unique
constraint and its Ethiopian shape check, but the column may be NULL when the number is not a
`+251` mobile. `kyc_status` is derived at provisioning from `phone_confirmed_at`
(`phone_verified` iff confirmed **and** the number normalized), and is never client-writable.

**Squatting is not a risk, and this is why.** An attacker who requests an OTP for a victim's number
creates an `auth.users` row — but the code goes to the **victim's handset**. Whoever enters the code
claims the single row for that number. The unique constraint therefore encodes the correct security
property: possession of the SIM proves identity. No name or metadata is copied from the signup
request (`raw_user_meta_data` is attacker-controlled); only `email`/`phone` facts that Supabase
itself verified are used.

**Roles are never self-assigned.** `roles[]` has no client grant; promotion to `ops`/`verifier`/
`admin` is a service-role act, audited (`write_audit`). `is_staff()` reads that column, so the whole
authorization surface reduces to one admin-only write.

**SMS provider.** doc 04 §14 names **Africa's Talking**. Supabase sends through its `send_sms` auth
hook, implemented as `supabase/functions/send-sms` (an Edge Function holding the AT key), so OTPs
leave via a local aggregator with Ethiopian delivery and no Twilio dependency. The hook is enabled
in `config.toml`; without `AT_*` secrets the function refuses loudly rather than silently dropping
codes.

## Consequences
- A signup has a profile immediately, unconfirmed: `kyc_status = 'unverified'`. Listing ownership
  works the moment the JWT exists; posting at Tier B requires `phone_verified`.
- Non-Ethiopian numbers authenticate but cannot reach Tier B until an ops process assigns a local
  number — visible rather than silent (`phone IS NULL`), and revocable.
- `public.users.phone` no longer mirrors `auth.users.phone` byte-for-byte: ours is **normalized**
  (`0911223344` → `+251911223344`), so joins on phone must go through `public.normalize_et_phone()`.
- Tests must exercise the real path: fixtures now insert `auth.users` only and let the trigger
  provision, which is how the original hole escaped detection.
