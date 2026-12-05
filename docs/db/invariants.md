# Database invariants — Phase 0

Every invariant has a named test. If you change the schema, change the test in the same PR.

| ID | Invariant | Enforced by | Tested in |
|---|---|---|---|
| I-L1 | `rental`/`vehicle` ⇒ Tier A; `property_sale`/`general_goods` ⇒ Tier B | CHECK `d001_vertical_tier` | 01 #1–2 |
| I-L2 | property listings carry `lease_years_remaining` (state-owned land, §2.2) | CHECK `property_requires_lease_years` | 01 #3–4 |
| I-L3 | a Tier A listing cannot be `active` without a live, passed verification that belongs to it | CHECK `tier_a_requires_verification` + trigger `trg_tier_a_requires_verification` + `publish_listing()` | 01 #7–9, 03 #13 |
| I-L4 | a Tier B listing can never carry badge fields | CHECK `tier_b_never_verified` | 01 #6 |
| I-L5 | `active` requires `published_at` | CHECK `active_requires_published_at` | 01 #9 |
| I-L6 | badge expiry must be after verification date | CHECK `badge_fields_verify_first` | 01 #10 |
| I-V1 | a `passed` verification names its verifier, date, expiry, reference | CHECK `passed_requires_evidence` | 02 #2 |
| I-V2 | a `failed` verification records findings | CHECK `failed_requires_findings` | 02 #2 |
| I-V3 | one live verification per subject; issuance refuses while one exists | partial unique index `one_passed_verification_per_subject` + `issue_verification()` | 02 #12 |
| I-V4 | reference numbers match `VRF-YYYY-NNNNNN` and are unique | CHECK + UNIQUE on `verifications.reference_no` | 02 #3, #7 |
| I-A1 | `audit_log` and `ledger_entries` are append-only | `DO INSTEAD NOTHING` rules | 04 #3–6 |
| I-A2 | ledger postings net to zero per book | Phase 2 escrow guard (test-local trigger today) | 04 #1–2, #8 |
| I-R1 | default-deny: every application table has RLS, clients hold no write grants on trust tables | migration 0007 + structural tests | 00 #1–7, 03 all, out-of-band check |

## Deliberately absent (by scope, not by omission)
- `release_escrow_tranche` — Phase 2, requires written legal opinion + `ESCROW_ENABLED=true`.
- `compute_trust_score` — Gate 7.
- Escrow accounts, payments, refunds — Phase 2 / Gate 6–7.

## Decisions recorded during Phase 0
- **D-002 · One verification write surface.** All verification writes go through `issue_verification` / `expire_verification`. No client INSERT/UPDATE grants exist on `verifications`.
- **D-003 · Lapse suspends, never hides.** When a live verification lapses, `expire_verification` moves an `active` Tier A listing to `suspended`. It does not stay live behind a stale badge.
- **D-004 · Verification lifecycle is pending → passed/failed and passed → expired.** Revocation and re-verification after failure are appended as new rows, never by editing evidence (`verifications_never_edited` intent; no UPDATE grant exists for clients).

## Alignment
Schema follows `04-technical-architecture.md` §5; see `spec-alignment.md` for every
renamed type, adopted structure, and each deviation with its reason and test.
