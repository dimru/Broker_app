# Technical Architecture — key extracts (full doc in Drive)

Source: Drive `04 — Technical Architecture.md` (35,623 bytes). Extract that governs engineering.

## §1 Principles
A1 **The database is the application.** Authorization, invariants, atomic multi-table ops live in Postgres (RLS + SQL functions). A client talking through RLS cannot bypass a policy; a Node API can forget one.
A2 Boring, managed, cheap. One Postgres, one CDN, one object store, one queue. No K8s/microservices/event bus in year one.
A3 Third-party failure is a design state: Chapa will go down, WhatsApp will rate-limit; browse/cache/queue must still work.
A4 Reads and writes have different budgets: reads from cache/CDN/edge, fast on 2G; writes few, correct, never silently lost.
A5 **Trust-critical surface = six functions:** `issue_verification`, `expire_verification`, `release_escrow_tranche`, `compute_trust_score`, `publish_listing`, `log_audit`. Named invariants, property-based tests, mandatory review. Everything else is ordinary CRUD.
   *(Brief §2.3 names `write_audit` instead of `log_audit`; brief is explicit → we use `write_audit`, flagged for sign-off.)*

## §2 Stack
Flutter mobile (Drift/SQLite offline) · Next.js App Router on Vercel (SSR/ISR, <100 KB JS) · Supabase (Postgres/Auth/Storage/Realtime/Edge Functions) · **RLS + SQL functions for authz** · Edge Functions only for webhooks + third-party calls + scheduled jobs · Search v1 = Postgres FTS + pg_trgm + PostGIS (Meilisearch trigger: p95>300ms or >50k listings) · **Cloudflare R2 + Images** (no egress) · Cloudflare CDN/WAF in front · **pgmq + pg_cron** queue/jobs · PostHog funnels/flags · Sentry · Axiom logs · Better Stack uptime · Resend email · Africa's Talking SMS · FCM/APNs · Codemagic mobile CI · pnpm+Turborepo.
**Explicitly rejected:** microservices, K8s, GraphQL, custom Node REST API, Redis, Kafka, self-hosted Postgres.

## §5 Data model — key DDL (authoritative)
```sql
create type vertical as enum ('rental','sale','vehicle','goods');
create type trust_tier as enum ('A','B');
create type listing_status as enum ('draft','pending_verification','active','paused','sold','expired','removed');
```
**listings**: tier default B; title; description; price_etb; sub_city text; geo geography(Point,4326); attributes jsonb; **search_vector tsvector generated** from title+description+attributes->>'searchable' (to_tsvector 'simple'); **verified_at, verifier_id, verification_ref, verification_expires_at** denormalised on listings; views; published_at; indexes: gin(search_vector), gist(geo), browse partial on active, gin(title trgm).
Constraint (intent): `tier_a_requires_verification` — Tier B, or not active, or verified_at+verifier_id+verification_ref+expires_at present and unexpired. *"The product's integrity in one line."*
**verifications**: subject_type (listing|property|vehicle|agent|org|user), subject_id, type (id|agent_licence|title_search|condition_report|vehicle_inspection|business), status (requested|queued|in_progress|passed|failed|expired|revoked), **assigned_to** (the named human), report_url, reference_no unique, **checklist jsonb [{item,result,note}]**, **limitations jsonb**, cost_etb, **sla_due_at**, performed_at, expires_at; queue index on (status, sla_due_at).
**Expiry enforced three ways, deliberately redundant:** write-time constraint · nightly pg_cron flips + re-tiers listings · read-time UI render rule so stale badge never shows even if cron lags.
**Escrow** = double-entry ledger tables (Phase 2): escrow_accounts, escrow_tranches (held|released|refunded|disputed), ledger postings.

## §16 Technical risks
RPC/plpgsql tangle → keep functions small/pure/pgTAP-tested, named by intent. Supabase coupling → plain Postgres, quarterly restore-to-Neon drill. Chapa outage → Payo fallback day 1 + direct telebirr progress. Amharic search → synonym/transliteration tables, Meilisearch trigger. Low-end perf regressions → real-device bench from week 2, budget checks in CI. **Escrow legal classification → counsel month 1, feature-flagged so rest ships regardless.** Verification throughput ceiling → ops console throughput, pricing signals demand before hiring.

## §17 Build order (mirrors brief gates)
W1–2 monorepo, Supabase local, migrations baseline, auth OTP, RLS harness, tokens Flutter+React, CI skeleton · W3–4 listings+tier constraint, media, search, ListingCard+VerificationBadge, SSR pages · W5–6 sell flow offline outbox, verification request→queue→issue badge (+audit+expiry), Evidence Sheet · W7–8 enquiries+inbox+SLA, WhatsApp Cloud API, notifications · W9–10 vehicle inspection booking, Chapa verification fees+boosts, receipts · W11–12 agent registry+profiles+reviews, saved searches, **ops console (moderation, disputes)**, analytics · W13–14 hardening, real-device perf, RLS pen pass, load test, store submission · W15–16 soft launch 1 sub-city.
**Phase 2 post-launch:** escrow ledger+release, lending, contracts/e-sign, subscriptions.
