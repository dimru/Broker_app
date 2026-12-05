# Deployment Plan — key extracts (full doc in Drive)

Source: Drive `05 — Deployment Plan.md` (19,932 bytes). Extract that governs engineering & ops.

## §1 Lead-time blockers (start week 0, not week 12)
| Blocker | Why | Lead time |
|---|---|---|
| Apple Developer | $99 intl card; org needs D-U-N-S | 2–4 weeks |
| Google Play | $25; new personal accounts need 12 testers × 14 days | 2–4 weeks |
| Chapa merchant | business licence, TIN, bank acct, reviewable website/app | 1–3 weeks |
| Direct telebirr | corporate docs | **3+ months** |
| Meta / WhatsApp Business API | business verification, trade licence, phone line | 2–4 weeks |
| SaaS payments (Vercel/Supabase/Cloudflare/Sentry/Codemagic) | need intl card | 1 week |
| .et domain | via Ethio Telecom, local docs | 1–2 weeks |

> Appoint an "accounts owner" in week 0. Card strategy: get one internationally-enabled card; test with $1 before depending on it.

## §2 Environments
local → preview (per PR, anonymised subset, branch DB) → staging (Chapa **sandbox**, anonymised) → production (manual approve). Branching `main` ← `develop` ← `feat/*`; no direct pushes to main including founders. `mask_pii()` after any prod copy; staging never holds real ID documents.

## §3 DNS/CSP (Cloudflare)
`{domain}` Vercel · `www` 301→apex · `app.*` Vercel · **`ops.*` Cloudflare Access (SSO + hardware key), never public** · `api.*` Supabase via Cloudflare · `staging`/`*.preview` password-protected · `status.*` Better Stack · `link.*` deep links.
Day-one: HSTS includeSubDomains 1yr · CSP report-only 2 weeks then enforce (allow Vercel, Supabase, Cloudflare Images, PostHog) · CAA · Access on ops/staging/preview · SPF/DKIM/DMARC on Resend · `/am/` `/en/` + hreflang (Amharic default for .et).

## §5 CI gates (web)
`supabase db diff --linked` (FAIL if schema changed without migration) · `supabase test db` (pgTAP) · unit/integration · build · **size-limit < 100 KB gz** · **Lighthouse LCP < 2.5s on 3G** · semgrep · gitleaks · Playwright E2E (search→detail→enquiry). Migrations run **before** app deploy, guarded by pg_dump snapshot to R2; failed migration aborts deploy, old build keeps serving.

Mobile: `flutter analyze`, `flutter test`, golden tests at 200% text Amharic+English, debug APK < 30 MB. Release via Codemagic on tag → internal → closed (20) → production. **`min_supported_version` force-upgrade gate** exists for incident-only use.

## §7 Launch runbook (condensed)
T-30: store accounts approved, Chapa live keys + small real payment, WhatsApp templates approved by Meta, lawyer+inspector capacity, 20–30 verified seed agents, bilingual legal pages, status page.
T-14: cutover rehearsal + full rollback drill; load test 500 searches / 50 enquiries / 20 payments; real-device QA (3 low-end Androids, 3G, offline→sync→conflict); TalkBack/VoiceOver through enquiry→offer→payment; **store screenshots from real seeded data, never fake listings**; ops training; support channel.
T-7: **freeze schema**, sitemap/hreflang/structured data validated, reconciliation vs ledger, **backup restore drill**, rollback plan pinned.
T-1: prod deploy + smoke test with real payment; flags: verification on, **escrow off (Phase 2)**, lending off.
T-0: submit; announce **one sub-city only**; war room 4h watching Trust+Money dashboards; first 10 transactions followed up by phone.

## §8 Store specifics
Apple: in-app account deletion mandatory (5.1.1v); privacy manifest; **test OTP bypass for reviewer**; 4.2 minimum-functionality risk. Google: data-safety form; account deletion URL + in-app; 12 testers × 14 days for new personal accounts. **Publish signed APK on website** (direct install is material in Ethiopia; also de-risks Play review).

## §11 Go-live checklist (engineering-relevant)
- RLS on **all** tables (CI test passes) · `service_role` absent from client bundles · pgTAP green (tier, ledger, RLS deny-cases) · backups restore-drilled · Sentry+Better Stack+PostHog live · bundle & Lighthouse gates green · load test passed · min_supported_version gate live
- Badge shows verifier name + date + reference on every listing · badge expiry enforced (constraint + cron + UI) · Evidence Sheet includes "what we did not check" · all-in cost block on rentals/sales/vehicles · "we don't sell your enquiry" at every enquiry point · empty/error/offline states · Amharic copy native-reviewed · account deletion works
- DPPA (1321/2024) reviewed; privacy/terms/cookie bilingual + consent versioned

## §13 Cost
Infra ≈ **$310–430/month** at launch. One-offs: Apple $99/yr, Play $25, domains ~$60/yr, low-end test devices ~$450, Amharic copywriter part-time from week 1. **The only unbudgetable item is legal** (escrow opinion + DPPA review) — get written quotes week 0.
