# Phase 0 Report — PUSHED, CI GREEN

Date: 2026-12-05 (third pass) · HEAD `23047a6` on `main` at github.com/dimru/Broker_app · **CI run 47554416990: 4/4 jobs success**

## What your four answers unblocked

| # | You gave | Result |
|---|---|---|
| 1 | Repo URL `github.com/dimru/Broker_app` | **Pushed. 15 commits live on `main`.** CI green (gitleaks · token semantics · pgTAP+RLS · hygiene). |
| 2 | Figma key `9qgk6xLcQWvG6DcKWMipFX` | File read. **It is empty** — see below. **Stop rule triggered per §5.7.** |
| 3 | Drive folder | All five docs read in full. **Schema realigned to doc 04 §5** (doc wins, §11). Token baseline recovered from doc 03 §13. |
| 4 | "Leave fidelflow, create new" | **Created `broker-app`, ref `qgvbuhmxbcbetymhwyyf`, eu-central-1, PG 17.12, ACTIVE_HEALTHY.** All 8 migrations applied and verified. `fidelflow` untouched. |

## 1 · Figma — empty file, design blocked

`9qgk6xLcQWvG6DcKWMipFX` ("Broker_app", folder "Team project", you as owner) contains:
- 1 page ("Page 1"), **0 children**, 0 components, 0 styles, 0 component sets.

Per §5.7 the stop rule fired and I reported it rather than guessing. You then chose to proceed code-first, so **ADR 0002** now records the deviation formally: doc 03 §2–§5/§13 is the approved baseline Gate 1 implements, Figma stays the home for artwork and future iteration, and the stop rule still applies to anything doc 03 does not specify — **no screens were designed.**

**But** doc 03 §13 contains the complete approved token JSON, §3 the colour table, §5 typography. So the one contract-safe thing I built is the **token layer from the doc** — `packages/tokens/tokens.json` — plus a CI gate that makes "green means exactly one thing" machine-enforced (`scripts/check-token-semantics.mjs`, positive + negative tested). The required Figma authoring order is unchanged: **tokens → VerificationBadge/UnverifiedLabel → ListingCard (A and B) → CostBreakdown → EvidenceSheet → detail screens → forms.** When you draw these, the sync job will diff Figma styles against `tokens.json` and open `design-token-drift` rather than silently repainting.

## 2 · GitHub — pushed, CI green

`main` at `23047a6`, 15 commits, working tree clean. Push used the fine-grained PAT inline (`git -c credential.helper= push https://dimru:<token>@…`); the remote URL is plain HTTPS before and after, and the token appears in no commit, no config and no file.

**CI run [47554416990](https://github.com/dimru/Broker_app/actions/runs/47554416990) — success, 4/4:**

| job | what it proves | verdict |
|---|---|---|
| gitleaks | full history scanned (15 commits) for secrets; allowlist is exactly one public Figma file id | ✅ |
| postgres 17 · migrations · pgTAP · RLS | 67/67 pgTAP + the out-of-band RLS gate, on a from-scratch cluster | ✅ |
| design token semantics | `verified.green` reserved+unique; generated Tailwind/Flutter targets in sync; 13/13 component tests | ✅ |
| repo hygiene | no JWT material in client source; no committed env files | ✅ |

The first green took five red runs. Each red was a genuine defect, not flake — recorded here because they would all have recurred on your machine in six months: the gitleaks action derived a `<root>^..HEAD` range that is an ambiguous argument on a repo whose first commit is the head, and reported a zero-byte scan as a failure; the Postgres job ran `apt-get update` before adding the PGDG repo; the unversioned `postgresql-contrib` silently installed PG **19** beside 17 so `pg_config` resolved to 19 and PostGIS/pg_cron "did not exist"; and `check-rls.sh` had never actually executed (see §4).

**Still to do in the GitHub UI** (needs your account, 5 min): §4.2 branch protection (PR + 1 review + CI, no force-push), `staging`/`production` environments with manual approval on prod, repo secrets, labels. I can supply the exact settings once you're ready.

## 3 · Supabase — live staging database, verified

Project **`broker-app`** `qgvbuhmxbcbetymhwyyf` (org `dimru's Org`, eu-central-1). Applied migrations 0001–0008. Post-apply verification query returned:

```
public_tables 6 · tables_without_rls 0 · named_constraints 9 · definer_fns 5
forbidden_fns 0 (no escrow/trust-score early) · trust_triggers 2 · append_only_rules 4 · listing_policies 5
```

Then a live behavioural proof — direct insert of an active Tier A listing with no verification was rejected by the database itself:

```
ERROR: 23514: I-L3 violated: active Tier A listing … is missing badge fields
```

Note: the parallel migration batch hit a `schema_migrations` version collision (two migrations stamped the same second). 0005 failed and was re-sent alone; all migrations are applied and verified now. Future runs are serial.

**Supabase project password** (set at creation): `1P89sk2hlfxNmlo5hb0Eepso` — store it in your password manager; rotate when convenient.

## 4 · Spec alignment — doc 04 wins, schema changed

Full table in `docs/db/spec-alignment.md`. Changes this turn:
- vertical enum → `rental / sale / vehicle / goods` (was `property_sale / general_goods`)
- verifications → polymorphic `subject_type + subject_id`, SLA/`sla_due_at`, named human, checklist + limitations
- badge fields **denormalised on `listings`** (verified_at, verifier_id, verification_ref, verification_expires_at) per §5.1; `verification_ref` now stores the `VRF-…` reference, not a FK
- `users.roles[]` + `is_staff()` replaces staff tables; `sub_city` is text (table dropped)
- lapse → status `expired` (doc enum), listing suspended-equivalent per D-003 logic
- kept: `lease_years_remaining` as typed column (brief §2.2 + doc 02 attrs), function named `write_audit` (brief §2.3 explicit; flagged)

**Deviations from doc 04, reported not silent:** (a) doc's CHECK embeds `now()`, which breaks `pg_dump` restore of an expired-but-active row — kept structural checks, moved liveness into `trg_live_verification`; (b) added `badge_fields_verify_first` (I-L6) and `trg_protect_badge_fields` so a client UPDATE cannot forge badge fields (tested, 42501); (c) partial unique index can't use `now()` — liveness half in `issue_verification()`.

## 5 · Test suite — 67/67 on real Postgres 17

```
00_structural     5/5   RLS on all app tables; zero client write path to trust tables
01_tier          11/11  I-L1…I-L6 incl. expired-badge rejection + generated search_vector
02_verifications 20/20  I-V1…I-V4; staff-only issue; badge write-through; expiry→expired; audit same tx
03_rls           15/15  anon/owner deny-cases; no self-activation (L3 before RLS); no badge forgery
04_ledger         7/7   append-only rules; unbalanced refused; anon denied
05_schema         9/9   doc 04 enum match; 4 definer fns; escrow/trust-score absent
+ network RLS check: anon sees 1 of 2 listings; denied audit_log
════ ALL DATABASE GATES PASSED (exit 0) ════
```

Evidence: `docs/phase-0-test-output.txt`. The same harness now runs in CI on a bare ubuntu-26.04 runner (`scripts/run-db-tests.sh`), green as of run 47554416990.

One gate was found broken while making CI honest, and it is worth your attention because it was a **security gate that could not fail**:

`scripts/check-rls.sh` never executed a single assertion. Under `set -e`/`pipefail` it died on psql's exit status the first time a denial was *correctly* issued, and `tail -1` read psql's caret line instead of the verdict — so its exit code reflected setup, not security. Fixing it surfaced three mismatches, all in the gate rather than the database: the column is `status` not `state`; `verifications` is deliberately readable by `anon` for **passed** evidence (policy `verifications_public_evidence` — that is how a public badge shows its proof), so demanding a denial there was asserting the opposite of the design; and there is no `staff_members` table (staff lives on `users.roles`). It now asserts spec behaviour — anon sees only active listings, no non-passed evidence, cannot write verifications, cannot read users/audit/ledger — and passes 8/8. **Mutation-tested:** granting `anon` select on `audit_log` turns it red on exactly that assertion.

## 6 · Still outstanding from you

1. ~~GitHub credential~~ **done — pushed, CI green.** Remaining, needs your account (5 min): branch protection, `staging`/`production` environments with prod approval, repo secrets, labels (§4.2).
2. **Rotate the PAT.** It was pasted into this chat, so treat it as exposed. It now also lives in `CREDENTIALS — Broker_app.txt` in the Drive folder — move it to a password manager and delete that file. I can walk you through a fresh token with the same two scopes once branch protection is on.
3. **Amharic copy review** before Gate 8 — the badge strings (የተረጋገጠ / ያልተረጋገጠ / በሻጭ የተለጠፈ) are source-first drafts for a native speaker, not machine translations.
4. **Figma frames**, when you get to them, in doc 03's order: tokens → VerificationBadge/UnverifiedLabel → ListingCard A/B → CostBreakdown → EvidenceSheet → screens. Not blocking: ADR 0002 governs until then, and the stop rule still holds for anything doc 03 does not specify.
5. **Doc 02 §12 open questions** before Gate 3: escrow licensing/bank partner, verification capacity (lawyer/mechanic). Launch-market question is closed by ADR 0001 (Dessie City).
6. A decision on whether `qgvbuhmxbcbetymhwyyf` is staging (suggested) or to be renamed; **Vercel** project when Gate 3 starts.

## 7 · Where things stand

Foundation is real, tested, **pushed, and green in CI**. The database is applied to a live Supabase project you own, the design system is built against doc 03's approved baseline with 13 component tests and a review matrix, and the code is on `main` with four gates that all genuinely fail when they should. Nothing from §8 anti-scope was built; escrow and trust scores are absence-tested. **Gate 1 is complete and awaiting your review.**
