# @wollonet/ops — ops console (first slice)

Queue + issue-verification. **Not deployable yet** — see
`docs/gate-4-ops-console.md` §"Why this cannot ship without auth".

## Run

```bash
pnpm install
cp .env.example .env.local     # public values only
pnpm --filter @wollonet/ops dev   # http://localhost:3001
```

## Test

```bash
pnpm --filter @wollonet/ops test                     # 9 validation tests, real module
node tests/badge-integrity.live.mjs                  # live probes, needs SUPABASE_* env
```

The validation tests import `src/lib/issue.ts` directly through a TypeScript
transpile loader (`tests/ts-loader.mjs`) so they exercise the shipped code, not a copy.

## The one rule

A verification can only be issued by a staff member, as themselves.
`issue_verification()` checks `is_staff()`, which reads `auth.uid()`. A service-key
call has no `sub` and is refused — verified live on staging. Do not "fix" that by
passing a service key.
