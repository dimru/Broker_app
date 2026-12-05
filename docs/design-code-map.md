# Design ↔ code map (§5.4)

Figma key: `9qgk6xLcQWvG6DcKWMipFX` — **empty as of 2026-12-05** (ADR 0002 governs).
When Figma components appear, each row gains a component key; until then the doc 03
section is the authority.

| Component | Doc 03 ref | Web (packages/ui) | Flutter (planned) | Status |
|---|---|---|---|---|
| VerificationBadge | §2.1–2.3 | `src/badge.js` · `resolveBadge()` + `.badge--*` classes | `VerificationBadge` widget | **logic done, 9 tests** |
| UnverifiedLabel | §2.2 | `resolveBadge(null)` → `unverified` view | same widget, state | **logic done** |
| ListingCard (Tier A) | §2.4 | matrix page §2 | `ListingCard.tierA` | token-level done |
| ListingCard (Tier B) | §2.4 | matrix page §2 | `ListingCard.tierB` | token-level done |
| CostBreakdown | §4.2 | `src/money.js` · 3 verticals | `CostBreakdown` widget | **logic done, 4 tests** |
| EvidenceSheet | §4.1 | matrix page §4 (static) | `EvidenceSheet` sheet | static done |
| SkeletonLoader | §8 | CSS shimmer in matrix page | `SkeletonLoader` | token-level done |
| EmptyState | R5, §15 | matrix page §5 with human exit | `EmptyState` | static done |
| OfflineBanner | §8 | matrix page §5 | `OfflineBanner` | static done |
| SyncStatusPill | §8 | matrix page §5 | `SyncStatusPill` | static done |
| Tokens (colour/type/space) | §3/§5/§13 | `packages/config/tailwind-preset.ts` (generated) | `apps/mobile/lib/core/theme/tokens.dart` (generated) | **generated, --check enforced** |

Rules: no component ships without default/loading/empty/error/offline/long-Amharic
states. A divergence found in review is recorded here, not in chat.
