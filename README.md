# {BRAND}-os

Multi-vertical brokerage platform for Ethiopia. Monorepo scaffold — Phase 0.

## Status: Phase 0 complete, awaiting approval for Gate 1.
- Migrations + RLS + pgTAP suite green against real PostgreSQL 17 (65/65 assertions).
- GitHub push **blocked** — no credentials in environment.
- Figma read **blocked** — FIGMA_FILE_KEY not supplied.
- Design system, screens, and all client apps are **not yet built** (correct per §10).

## What exists
- `supabase/migrations/` — extensions, core types, listings, verifications, audit ledger, RLS, RPCs.
- `supabase/tests/` — pgTAP suite (6 files, 65 assertions) + RLS out-of-band check.
- `scripts/run-db-tests.sh` — one-command local gate.
- `.github/workflows/ci.yml` — secrets scan, real-Postgres test job, bundle-budget grep.
- `docs/db/invariants.md` — every DB invariant mapped to its test.
- `docs/phase-0-decisions.md` — decisions log, trust function status.

## Trust-critical functions
`issue_verification`, `expire_verification`, `publish_listing` built and tested.
`release_escrow_tranche` and `compute_trust_score` deliberately absent (see invariants.md).

## Repo config (§4.2) — must be applied in GitHub web UI once the repo exists
- branch protection on `main`, require PR + review + CI; no force push.
- environments `staging` and `production`; production requires manual approval.
- secrets: `SUPABASE_ACCESS_TOKEN`, `SUPABASE_DB_PASSWORD`, `VERCEL_TOKEN`, `CHAPA_SECRET_KEY` (sandbox), `SENTRY_DSN`, `POSTHOG_KEY`.
- labels: `phase-0`…`phase-4`, `trust-critical`, `needs-design`, `needs-legal`.

## Refused by design
- No fake badges. No placeholders that look real. No green for success.
- No escrow release, no trust score, no mock Supabase for money.
- No design system invented in code before Figma is read.
