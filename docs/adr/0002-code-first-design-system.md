# ADR 0002 · Code-first design system (deviation from "Figma is the source of truth")

**Status:** accepted (owner approved by saying proceed after the empty-Figma report, 2026-12-05)
**Related:** brief §5 (Figma is design source of truth), §5.7 stop rule; doc 03 §2–§5, §13.

## Context
The Figma file `9qgk6xLcQWvG6DcKWMipFX` contains one empty page — zero frames, styles or
components. §5.7 forbids inventing a design system in code *without a baseline to
implement*. Doc 03, however, is an **approved baseline**: it specifies every colour
with contrast ratios (§3), the full type scale and Ethiopic overrides (§5), component
anatomy down to glyph and radius (§2), the token JSON (§13), and the review gates
(320px, +35% Amharic, 200% type, grayscale, deuteranopia/protanopia).

## Decision
Build Gate 1 in code, against doc 03, with tokens as the single source
(`packages/tokens/tokens.json` → generated Tailwind preset + Flutter theme). Figma
remains the intended home for *artwork and future visual iteration*; when frames arrive,
`scripts/` diff will compare published styles against `tokens.json` and open
`design-token-drift` rather than silently repaint the trust badge (§5.2).

## What this does NOT license
- No invented colours, sizes or spacing: everything traces to doc 03 §3/§5/§13.
- No screen design before the trust components pass the Gate 1 review matrix.
- No badge without a record: the component takes a verification record and refuses to
  render green without verifier name + date + reference (`packages/ui/tests`).
- No machine-translated copy: Amharic strings in `badge.js` are source strings marked
  for native-speaker review, not translations.

## Consequences
- `packages/ui` ships pure component logic (testable) + a static review matrix page
  (`gate-1-design-system.html`) that needs no framework or network to review.
- React/Flutter renderings must consume the same logic; drift between them is a bug,
  tracked in `docs/design-code-map.md`.
- If the team later adopts Figma-authored components, the sync job becomes the source
  for *values*, and this ADR's generated outputs stay the single write path to code.
