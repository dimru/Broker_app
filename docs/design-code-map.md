# Design ↔ code map (§5.4)

Figma key: `9qgk6xLcQWvG6DcKWMipFX` — **empty as of 2026-12-05** (ADR 0002 governs).
When Figma components appear, each row gains a component key; until then the doc 03
section is the authority.

| Component | Doc 03 ref | Web | Flutter (planned) | Status |
|---|---|---|---|---|
| VerificationBadge | §2.1–2.3 | `apps/web/src/components/VerificationBadge.tsx` · `.seal--*` | `apps/mobile/lib/ui/verification_badge.dart` | **built** — filled + 3px rule + ✓ (verified), outlined ⚪ (unverified), amber (expired) |
| UnverifiedLabel | §2.2 | same component, `badge={null}` | same widget, state | **built** |
| ListingCard (Tier A / B) | §2.4 | `ListingCard.tsx` | `ListingCard` | **built** — identical geometry; only trust language differs; elevation and all-in line included |
| CostBreakdown | §4.2 | `allInCost()` in `src/lib/listing.ts` + listing page | `CostBreakdown` widget | **built** — derived from stored attributes only; returns null rather than guess |
| EvidenceSheet | §4.1 | listing page, `#evidence` | `EvidenceSheet` sheet | **built** — all five doc steps incl. the limitation list |
| EmptyState | R5, §15 | `.empty` on home + browse | `apps/mobile/lib/ui/chrome.dart` | **built** — human exit (phone), never "contact support" |
| SkeletonLoader | §8 | `.skeleton` in globals.css | `SkeletonLoader` | token-level, **not yet used by a route** |
| OfflineBanner | §8 | — | `apps/mobile/lib/ui/chrome.dart` | **built on mobile**, shown when a read fails for network reasons; not on web |
| SyncStatusPill | §8 | — | `_SyncPill` in `apps/mobile/lib/ui/app_shell.dart` | **built** — ink while waiting, warning colour when it needs the user |
| Tokens (colour/type/space) | §3/§5/§13 | `packages/tokens/tokens.json` → CSS custom properties | `apps/mobile/lib/core/theme/tokens.dart` (generated) | **generated, --check enforced** — incl. the three tibeb yarns, so the phone's chrome is the same cloth |
| Badge rule (the trust logic) | §2 | `apps/web/src/lib/badge-core.mjs` | `apps/mobile/lib/core/badge/badge_rule.dart` | **ported and tested** — 11 shared cases run on both platforms; a divergence is a red suite, not a review note |
| Money / all-in line | §4.2 | `formatEtb()` in `badge-core.mjs` | `apps/mobile/lib/core/money/etb.dart` | **built** — exact figures, ብር suffix in Amharic; `formatAllIn` refuses Tier B |
| Offline outbox | §8 | — | `apps/mobile/lib/core/outbox/outbox.dart` | **state machine built and tested** — idempotent client ids, per-entity ordering, rejected vs stalled; persistence (Drift) not yet wired |

### Mobile: what exists and what does not

`apps/mobile` has a **shell** as of 2026-12-05: five tabs, browse, listing detail
with the five-step evidence sheet, sell, and profile. The trust logic that must not
diverge from the web is still pure Dart and still runs in CI with no Flutter and no
device — 53 tests — plus 10 widget tests under `flutter test`.

What is **not** there, and should not be described as if it were: no persistence
(the outbox is in memory), no sync loop, no sign-in, no enquiries, no notifications,
no release build, no store listing. Full detail in `docs/mobile-shell-status.md`. Per doc 04's own timeline the shell is a W5–6 item and the
store submission is W13–14; the web read-side was sequenced first (ADR 0005).

The previous version of this table claimed several components were "static done"
in a "matrix page" that does not exist in the repo. That was wrong, and a design
map that overstates is worse than none. The rows above were checked against the
files. Verified green remains reserved to `.seal--verified` and no other selector
may use it.

Rules: no component ships without default/loading/empty/error/offline/long-Amharic
states. A divergence found in review is recorded here, not in chat.

## Fonts

Inter is self-hosted (`apps/web/public/fonts/Inter-{Regular,SemiBold}.woff2`,
45 + 46 KB) — instanced from the variable font to the two weights the UI uses and
subset to Latin. Noto Sans Ethiopic is self-hosted and subset to Ethiopic + Latin.
Both OFL, licences in `public/fonts/licenses/`.

Because Inter carries **no Ethiopic glyphs** and its `unicode-range` excludes the
block on purpose, the Latin stack must fall through to Noto — otherwise a mixed
run like "12,000 ብር" renders as tofu. `apps/web/tests/font-fallback.test.mjs` pins
this; it has broken twice.
