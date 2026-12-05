# Phase 0 decisions log

## Resolved decisions
- **GitHub connector unavailable.** The build brief requires a GitHub repo (§4.1, §10.2). No GitHub connector is exposed in this session and no `GH_TOKEN` exists in the environment. I cannot create a remote or push. The monorepo is built and committed locally with a complete `.github/workflows/ci.yml`, `.gitignore`, and conventional-commit history. **I need either (a) a `GITHUB_TOKEN` with `repo` + `workflow` scopes, or (b) an empty repo URL + SSH key.** Delivery of the monorepo is complete; remote push is blocked on credentials.

## Decisions taken with explicit rationale (report, don't silently choose)
- **D-001 carried forward as the schema's ground truth.** All Tier A/B behaviour is enforced at the database as CHECK constraints + trigger + RPCs. It is impossible to bypass from any client.
- **Local real-Postgres gate stands in for Supabase.** The Supabase CLI requires Docker, which is unavailable here. The test harness runs `postgres:17 + pgTAP + PostGIS` on the host. The migration set, RLS policies, and pgTAP suite are the same artefacts you push via `supabase db push`. The only shim is `auth.uid()` / the `anon`, `authenticated`, `service_role` roles — recreated exactly as Supabase defines them, plus `auth.users` (skeleton). This is tested in `supabase/tests/00_structural_test.sql` and every RLS test runs real role switching.
- **No Figma file key.** The design brief (§5.1) requires a Figma file key from the human. None was supplied. Design read, token extraction, and the design-code map are **blocked**. The `{FIGMA_FILE_KEY}` placeholder is carried through the repo as specified in §0.
- **No reference docs (01–05).** They are not present in Google Drive or Dropbox, and there is no local copy. The build proceeds against the content embedded in this brief. If the docs disagree, §11 says the docs win and I will re-align once provided.

## Escrow stays dark
`ESCROW_ENABLED = false`. `release_escrow_tranche` is explicitly not implemented in Phase 0 (asserted in `05_schema_sanity_test.sql`: `select count(*) from pg_proc where proname in ('release_escrow_tranche', 'compute_trust_score') = 0`). Ledger tables exist with append-only rules, but no money movement function.

## Trust-critical surface status (six functions, §2.3)
| Function | Status |
|---|---|
| `issue_verification` | **Built, SECURITY DEFINER, tested** |
| `expire_verification` | **Built, SECURITY DEFINER, tested** |
| `publish_listing` | **Built, SECURITY DEFINER, tested** |
| `write_audit` | Built as internal helper, called by all three |
| `release_escrow_tranche` | **Not built** — Phase 2, gated on `ESCROW_ENABLED` + legal opinion |
| `compute_trust_score` | **Not built** — Gate 7 |
