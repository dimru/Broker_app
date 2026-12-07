# @wollonet/web — Gate 3, read-side slice

Browse → listing detail → evidence sheet. **No write flow, no auth UI yet**
(see `docs/adr/0005-gate-3-sequencing.md`).

## The rule this app exists to keep

A green seal appears **only** when a stored `verifications` row exists, is
`passed`, names its verifier, carries performed/expires dates, has a reference
equal to the listing's `verification_ref`, and has not expired. Every other case
downgrades, and the page says *which* case it is rather than showing a vague grey.

The rule lives in `src/lib/badge-core.mjs` (plain ESM, no deps). `apps/web/tests/`
executes that exact file — not a copy — and `badge-parity.test.mjs` asserts it
agrees with `packages/ui/src/badge.js`, so web and Flutter can never disagree
about what "verified" means.

The database enforces the same invariant independently: `trg_live_verification`
rejects any insert/update that puts a listing into `active` with a badge pointing
at a missing or expired verification. Both layers were exercised on staging.

## Running it

```bash
pnpm install
cp .env.example .env.local     # then fill in the two public values
pnpm --filter @wollonet/web dev
```

`.env.local` needs only **public** values:

```
NEXT_PUBLIC_SUPABASE_URL=https://<project>.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=<anon or publishable key>
```

Never put a service-role key here. Every query runs as `anon` under RLS; if a
browse page can see something it shouldn't, that is an RLS bug to fix in the
database, not to work around with a privileged key.

With no keys set, every page renders an honest "not configured" notice and an
empty list — it never invents listings.

## Tests

```bash
node --test apps/web/tests/          # 17 tests: badge rule, parity, ETB formatting
node scripts/check-web-tokens.mjs    # CSS may only use design tokens; green is badge-only
pnpm --filter @wollonet/web build    # typecheck + production build
```

## Fonts

`public/fonts/NotoSansEthiopic-{Regular,SemiBold}.woff2` are subsets (Ethiopic +
Basic Latin) of upstream release **NotoSansEthiopic-v2.102**, OFL 1.1
(`public/fonts/licenses/`). 140 KB total. Regenerate with `fontTools.subset`;
do not fetch fonts from a CDN at runtime — the app must render Amharic on a slow,
unfiltered 2G connection.

## Deliberate omissions

- No create-listing form, no media upload (needs R2, not provisioned).
- No auth. The "Sell" affordance arrives with Gate 2 completion.
- Seed fixtures on staging are prefixed `[FIXTURE]` and are removed by
  `docs/db/fixtures-rollback.sql` before any real data lands.
