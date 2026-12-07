# Gate 4 · Ops console (first slice) — status

Date: 2026-12-05 · live project `qgvbuhmxbcbetymhwyyf` (staging) · production web at
`https://wollonet-web.vercel.app`

## Scope of this slice

Doc 02 §IA calls the ops console "first-class, not an afterthought — our competitive
advantage is operated, not engineered." This slice builds the two screens that
create and triage trust, and nothing else:

| Built | Not built (deliberately) |
|---|---|
| Verification queue (`/`), SLA-ordered, staff-only | Moderation, disputes, escrow ledger, lender panel |
| Issue verification (`/issue`) with checklist + limitations | Agent registry admin, analytics |
| `issue_verification()` path, end-to-end | Sign-in UI (blocked on Gate 2 SMS) |
| Server-side token handling, validation | Bulk actions, assignment, notes |

## The design decision that matters: issuance runs as the human

The first version of `apps/ops/src/lib/issue.ts` called the RPC with the **service
key**. It could never have worked, and the reason is the whole point of the badge:

> `issue_verification()` opens with `if not public.is_staff()`, and `is_staff()` is
> `auth.uid() is not null and roles && {ops,verifier,admin}`. Under a service key
> `auth.uid()` is NULL — there is no JWT `sub` — so every issuance raises `42501`,
> regardless of who clicked.

Had it *appeared* to work, it would have meant issuing badges with **no attributable
human**, which is precisely what a verification badge exists to prevent. So the
module was rewritten to take the staff member's access token and do every step as
them:

- reading their roles → RLS `users_select_own`
- calling `issue_verification()` → `authenticated`, re-gated by `is_staff()`

No service key is involved in the issuance path at all.

## Verified, on the real database

| Check | Result |
|---|---|
| Non-staff token → API | `403 not_staff` |
| No token → API | `401 no_token` |
| Empty checklist → API | `400 invalid_input` (a badge with no findings is not a verification) |
| Staff role → `issue_verification()` | `passed`, `VRF-2026-000003`, verifier `Hanna Tesfaye` |
| Same, replayed **on staging** as a real staff identity | `VRF-2026-000007`, verifier `Dawit Alemu`, badge written (rolled back) |
| Verifier row with **no name** | `22023 verifier … has no name on file` (see below) |
| Badge fields written atomically | `verification_ref` set, `verifier_id` non-null, expiry live |
| Audit row | 1 row, same transaction |
| Service key attempt (live staging) | `42501` — confirms the hypothesis above |
| Queue view, customer token | **0 rows** |
| Queue view, staff token | row visible |
| Queue view, anon | `42501` no grant |

The happy-path run is the *exact SQL* the API executes, in a transaction that was
rolled back, on the same migration set. It is not a re-implementation.

## Why this cannot ship without auth

`apps/ops` takes an access token **from a form field**. That is fine for a staging
tool on a laptop and unacceptable for `ops.*`, which doc 05 §3 puts behind Cloudflare
Access + hardware key. Consequently:

- the app is **not deployed**, and `authentication required` is not something the
  README pretends to have;
- the queue page states plainly that no token is configured rather than rendering an
  empty queue — an empty queue that looks healthy is the worst failure an ops screen
  can have;
- `loadQueue()` returns `needsMigration: true` if the view is absent, and never falls
  back to a raw table read (which would leak in-flight requests to whoever holds the
  page).

When Gate 2 unblocks, `/issue` replaces the token field with a server-side session
and the route stops accepting a token in the body.

## Database additions

`20261205001000_ops_queue.sql` — `public.ops_verification_queue`, a
security-definer view filtering on `is_staff()` and joining the listing title.
Non-staff get **zero rows, not an error** (avoids a probing oracle for customers).
`anon` is explicitly revoked.

`supabase/tests/07_ops_queue_test.sql` — 4 assertions, including that a signed-in
customer sees zero rows while staff see the row.

`20261205001100_verifier_must_be_named.sql` — issuance refuses a verifier with no
name. `08_verifier_named_test.sql` — 3 assertions: the column is nullable, the
nameless verifier is refused with a name-shaped message, and the same call succeeds
once the verifier is named.

Local suite: **9 files, 106 assertions, all green.** Both migrations are applied to
staging (`qgvbuhmxbcbetymhwyyf`); `issue_verification` there has exactly one
signature and both guards.

## Reference numbers are burned on rollback, and that is correct

During staging verification, issuances were executed and rolled back. The
verifications table shows `VRF-2026-000001…000004`; none of `000005`, `000006`,
`000007` exist. That is `nextval` behaving as designed — sequences are non-transactional.

Gaps are the right trade: a sequence that rolled back would hand out a *duplicate*
reference to the next caller, and two different verifications sharing a reference is
far worse than a gap. But an auditor seeing `…004` then `…007` may reasonably ask what
happened to `005` and `006`, so it is written down here rather than left to inference.

## The live integrity probe

`apps/ops/tests/badge-integrity.live.mjs` attempts six states the schema must forbid,
against staging, and asserts each is refused:

| Attempt | Error |
|---|---|
| `passed` with no verifier/ref/dates | `23514` `passed_requires_evidence` |
| `passed` naming a verifier but no reference | `23514` |
| `failed` with an empty checklist | `23514` `failed_requires_findings` |
| Improvised reference (`REF-1`) | `23514` `reference_no` |
| Expiry before the performed date | `23514` `expiry_after_verification` |
| Tier B verification via the RPC | `42501` — **wrong reason: no staff identity** |

The last row is recorded rather than hidden. It was initially reported as "Tier B
refused", which it was not: the RPC stopped at the staff check before ever reaching
the Tier B rule. The Tier B rule is proven where it *can* be proven without a signed
staff JWT — at the listing level, in `01_tier_constraints_test.sql`, where
`d001_vertical_tier` and `tier_a_requires_verification` reject it on write.

To close this properly an owner-supplied project JWT secret is needed to mint a
staff token; the connector deliberately does not expose it. Until then the claim is
"Tier B is refused at the listing level and in the RPC's own guard order", not
"Tier B is refused by a staff-authenticated RPC call".

## Two things testing found that reading would not have

**1. `CREATE OR REPLACE` silently added a duplicate function.** The new name-guard
migration was first written with `p_type text`, but the original takes the enum
`verification_type`. `CREATE OR REPLACE` keys on argument types, so it did not
replace anything — it created a *second* `issue_verification`. The surviving old
signature then rejected the documented happy path. Caught by `05_schema_sanity`
counting five security-definer functions instead of four. Fixed the signature, and
added an assertion that `issue_verification` has exactly one signature, so a future
retype fails loudly instead of silently forking the issuance path.

**2. The nameless-verifier gap.** `users.name` is nullable, and nothing stopped a
staff user issuing with no name on file — which failed *late*, inside the insert, as
`passed_requires_evidence`. That message points at the checklist when the actual
problem is "the badge can't name anyone." `issue_verification()` now refuses up front
with `22023 … has no name on file; a badge must name a person`. Proven on staging.

(Also worth recording: my first attempt at proving #2 nulled the *wrong user's* name —
`users_update_own` restricts updates to your own row, so the update silently touched
zero rows and the test "passed" issuance for the wrong reason. The lesson is the same
one the Tier B probe taught: check that the precondition actually took effect before
believing the result.)

## A CI failure worth recording

The ops tests passed locally and failed in CI. Cause: the design-token CI job installs
**no dependencies** (it runs token checks and `node --test` on plain files), so the
TypeScript transpile loader had nothing to import. The first fix was a regex type-
stripper — which I abandoned after reading its output: it corrupted object literals
(`{ ok, code, message }` → `{ ok, code: "invalid_input" }`). A stripper that silently
mangles code can make a test pass for the wrong reason, which is worse than a red build.

The real fix is structural: the validator lives in `src/lib/validate-issue.mjs` as
plain ESM, `issue.ts` imports and re-exports it, and the tests import the `.mjs`
directly. No loader, no transpile, no duplicated copy — verified by running the suite
in a directory with **no `node_modules` at all**, which is exactly CI's condition.

## Next

1. Sign-in (needs Gate 2's SMS key) → remove the token field.
2. `ops.*` behind Cloudflare Access, deployed only then.
3. Assignment + notes on the queue (currently read-only triage).
