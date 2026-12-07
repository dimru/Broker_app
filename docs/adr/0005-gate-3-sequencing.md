# ADR 0005 · Gate 3 sequencing: ship the read side before the write side

**Status:** accepted (owner delegated the call, 2026-12-05) · **Related:** ADR 0004 (SMSHub), Gate 2 status doc
**Date:** 2026-12-05

## Context

Two things are true at once:

1. **Gate 2 is blocked on the owner**, not on engineering: `SMSHUB_API_KEY`, the hook secret, and
   enabling the hook are all single CLI calls only the owner can run. Nothing I build can unblock them.
2. **Gate 3 (the first user-facing surface) has not started.** `apps/web` is a `.gitkeep`, `apps/mobile`
   is a generated theme file, and the database already contains the hard part — listings, verifications,
   RLS, and the badge invariants — with no UI reading it.

The tempting move is to build the "sell" flow first, because it produces something to show (a listing
gets created). The safer move, and the one this ADR chooses, is the opposite.

## Decision

**Build the read side of Gate 3 first: browse → listing detail → the evidence sheet.** Specifically:

- **W1–2 slice only** of doc 04 §17, and only the read half: SSR listing pages, `ListingCard`,
  `VerificationBadge`, filters, and the evidence sheet that shows *why* a badge exists.
- **No write flow yet.** No create-listing form, no media upload, no verification request UI.
  Those land once the read side is proven against real, RLS-shaped data.
- **Web first, Flutter later.** SSR is where SEO and the "verify before you buy" story pay off,
  and it's testable in CI without an emulator.
- **The deployed Supabase project is treated as staging from this point.** That resolves the open
  question in `PHASE-0-REPORT.md` §6 — `qgvbuhmxbcbetymhwyyf` is staging; production gets a separate
  project before launch.

## Why this order

| Building the read side first | Building the sell flow first |
|---|---|
| Exercises the **hardest invariant** (the badge) immediately, against real data | Exercises the easiest part (CRUD) and defers the risk |
| The badge is the product; if it renders a lie, nothing else matters | A working form with a fake badge is worse than no form |
| No auth surface yet → no new RLS/policy risk while Gate 2 auth is still blocked | Requires phone OTP to work, which is **blocked on the owner** |
| Fully testable in CI: pure components, no device needed | Media upload needs R2/Cloudflare, not yet provisioned |

The single most dangerous thing this codebase can do is show a green check that isn't backed by a
stored verification row. Building that component first, behind its evidence requirement, is the
cheapest possible insurance.

## Consequences

- **A browse-only site is shippable and honest.** Tier A listings show real, attributed, dated badges;
  Tier B shows a grey unverified label. No "coming soon" theatre.
- **The evidence sheet is a first-class page, not a tooltip.** Doc 03 §2.3 demands the badge be
  clickable through to its evidence; that constraint is easier to honour when it's the first thing built.
- **When Gate 2 unblocks**, the sell flow plugs into an existing, tested read side rather than forcing
  a redesign. Auth state simply switches the "Sell" affordance on.
- **Flutter parity is deferred**, not dropped. The badge and money logic already exist as pure
  functions precisely so the Flutter port can reuse the *rules*, not re-derive them.

## What would change this decision

If the owner prioritises demoing a listing-creation flow over browsing, or if a verification partner
needs the ops console before the public site, this order is wrong — but neither is true today.
