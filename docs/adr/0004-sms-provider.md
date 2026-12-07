# ADR 0004 · SMS provider: An Ethiopian aggregator, not Africa's Talking

**Status:** accepted (owner chose SMSHub) · **Supersedes:** ADR 0003 §"SMS provider", doc 04 §14 stack line
**Date:** 2026-12-05

## Context

Doc 04 §14 names **Africa's Talking** as the SMS gateway. Research today found three things the
document could not have known when it was written:

### 1. Africa's Talking is ~14× the local price

| Source | Ethio Telecom price / SMS |
|---|---|
| Africa's Talking published Ethiopia rate card | **ETB 9.50** (flat, all plans) |
| SMSHub (Addis-based, prepaid birr) | **ETB 0.70** |
| 251SMS (Addis-based) | ETB 0.45 → 0.23 at volume |
| FalconVAS (claims) | ETB 0.163 at enterprise volume |

At 10,000 OTPs/month that is **ETB 95,000 (~$1,100) versus ETB 7,000 (~$80)**. For a product whose
whole wedge is "anyone with a verified phone", authentication volume is the growth curve — this
difference compounds.

### 2. Sender ID registration is now mandatory, and it needs a business licence

Ethio Telecom requires a registered alphanumeric Sender ID for A2P traffic, and **from
8 October 2026 — already past — unregistered sender IDs are blocked on that network.**
Registration needs a **business licence**, registration certificate, authorization letter,
VAT number and content samples (Twilio, Vonage, Telnyx, 8x8 and eSMS all document the same list).
Lead time ≈ 9–10 business days.

The consequence nobody had recorded: **OTP on Ethio Telecom cannot go live before the business
licence exists.** No provider choice changes that.

### 3. One provider removes the licence blocker

**SMSHub** (smshub.et, Addis Ababa) verifies an **individual with a Fayda National ID** — no
business licence, no company paperwork — and sends to both Ethio Telecom (09…) and Safaricom (07…).
They add your verified name as a signature, which is what the Ethio Telecom sender-ID rule exists
to guarantee. 10 free SMS on approval, then ETB 0.70/credit, credits never expire, top-up by
telebirr/CBE Birr/M-Pesa/Chapa.

## Decision

Use **SMSHub** for launch, with **Africa's Talking kept as the documented fallback**.

Because the phone is hard-coded to AT's API shape inside `send-sms`, this ADR should land as a
**provider abstraction** — `SMS_PROVIDER=smshub|africastalking|android_gateway` with one adapter
per provider behind the existing hook. Switching should be a secret change, not a redeploy of
logic.

## Options considered and why not

| Option | Verdict |
|---|---|
| **Africa's Talking** | Works, but 14× price and needs the licence anyway. Keep as fallback (doc of record; largest footprint). |
| **FalconVAS** (free 500/mo) | Cheapest *sounding*, but **no independent footprint found** — the only search hits were an unrelated crypto scam with a similar name. Claims CBE/Telebirr/ERCA as customers with no public corroboration. Do not put a verification-code path on an unverifiable vendor. Revisit if someone vouches. |
| **SMSHub** | **Chosen.** Addis-based, Fayda-ID onboarding (unblocks us pre-licence), birr pricing, real API docs, test mode. Caveats: free tier is 10 SMS (testing only, not a launch budget); Safaricom costs 2 credits; treat as a small vendor until it has a track record. |
| **251SMS** | Credible (INSA audit, direct Ethio Telecom, ETB 0.45) but requires the **business licence** — a good *post-licence* upgrade path at lower unit cost. |
| **textbee (Android + local SIM)** | Free tier 300/mo, no sender ID needed **because it sends from a phone**. But: needs an always-on handset, 10–15 msgs/min, consumer-SIM filtering risk, no brand name on the message. Acceptable as a **dev/staging** path only — an OTP provider that depends on one phone staying charged is not a launch dependency. |
| **Yegara free OTP gateway** | Free with a domain purchase, OTP-only. But no hard limit *and* no SLA, from a web-hosting company — fine for a demo, not for authentication. |
| **Twilio / eSMS / SMS.to** | $0.31–0.34/segment to Ethiopia. Absurd at our volume. |

## Consequences

- **An honest product limitation.** Before the licence, buyers verify by phone but the *listing*
  cannot carry a business-verified identity — consistent with doc 02's Tier B ("anyone with a
  verified phone"), so nothing is blocked. It does mean Tier A verifiers/agents cannot be onboarded
  until the licence exists. That is a business lead-time item, not an engineering one.
- **The 8 Oct 2026 sender-ID cutoff is already in force.** Any plan that assumed "we'll register
  later" is invalid.
- Personal Data Protection Proclamation 1321/2024 requires controllers to register with the ECA —
  another licence-dependent item, and a reason the business entity must exist early.
- Keep the `send_sms` hook interface; only the adapter changes.

## Implementation notes (added 2026-12-05, on acceptance)

**Status → accepted.** The owner chose SMSHub; Africa's Talking remains selectable via
`SMS_PROVIDER` for fallback, per the decision above.

### The hook is not authenticated with a bearer token

`send_sms` is invoked by **Supabase Auth Hooks**, which sign requests using
**Standard Webhooks**, not `Authorization: Bearer <secret>`. The first implementation checked a
bearer token and would have rejected every genuine OTP — a silent launch failure. The deployed
verifier now does what the platform actually sends:

- HMAC-SHA256 over the literal string `"{webhook-id}.{webhook-timestamp}.{raw body}"`,
  where the raw body is read with `req.text()` **before** parsing (re-serialised JSON never matches);
- key = the configured secret minus its `v1,whsec_` prefixes, then base64-**decoded** to raw bytes;
- `webhook-timestamp` must be within ±300 s of now;
- `webhook-signature` may carry several space-delimited `v1,<sig>` entries — any one may match;
- `SMS_HOOK_SECRETS` may hold several pipe-delimited secrets for rotation; a single
  `SMS_HOOK_SECRET` is still honoured as a legacy fallback;
- any malformed secret entry is skipped **with a log line** (a silently skipped secret looks like
  a wrong password — that exact failure cost an hour);
- no usable secret, or a failed check, returns **401** before any provider work.

### Verified against the live endpoint (v11, `verify_jwt=false`)

| Request | Result |
|---|---|
| Correctly signed, secret configured, no `SMSHUB_API_KEY` | **502 `sms_not_configured`** — signature accepted, nothing sent |
| Body altered after signing | **401** |
| Signed with a secret the function does not hold (e.g. after deletion) | **401** |
| Unsigned | **401** |

The 502 is the expected steady state until the real `SMSHUB_API_KEY` is supplied; it proves the
verification gate accepts genuine traffic without spending credits. Unit coverage lives in
`supabase/functions/send-sms/verify.test.mjs` (12 cases) and runs in CI alongside the adapter tests.
