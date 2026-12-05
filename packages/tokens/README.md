# packages/tokens

Single source for design tokens. Generated from figma via `scripts/sync-tokens.*`
(Gate 1) into two targets only:

- `packages/config/tailwind-preset.ts` (web)
- `apps/mobile/lib/core/theme/` (Flutter)

Hand-editing either generated target is forbidden (§5.2).
No token values are authored here until the Figma file has been read — the
approved baseline lives in `03-design-rules-and-system.md` §13, which we do not
have yet. Do not invent a palette in code.
