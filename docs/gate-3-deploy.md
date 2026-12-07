# Gate 3 · Deploy — what is live and how it gets there

Live: **https://wollonet-web.vercel.app** · project `wollonet-web` · branch `main`

## What is deployed

`apps/web` only. The ops console (`apps/ops`) is deliberately **not** deployed — see
`docs/gate-4-ops-console.md`, section "Why this cannot ship without auth".

## How a deploy happens

Two paths exist. Only the first one is real today.

| Path | Status | Notes |
|---|---|---|
| Vercel Git integration (deploy on push) | **not available** | Needs the GitHub App installed by the repo owner (an OAuth step). Without it Vercel cannot see pushes. |
| `.github/workflows/deploy-web.yml` (CLI from Actions) | **wired, idle** | Runs after a successful `ci` on `main`, skips with a notice while `VERCEL_TOKEN` is unset. |
| Manual deploy via the Vercel connector | **in use** | What produced the current live build. Recorded per deployment below. |

So: **pushes do not auto-deploy today.** A live site that lags `main` is the expected
state until one of the two "not available / idle" rows becomes active. Anyone
reading the site should check which sha it came from.

### Deployments recorded

| Deployment | sha | Result |
|---|---|---|
| `dpl_7N9kjr5YPMaccBtdZVc8Y3Se8bRP` | `562cd68` | READY, alias assigned, 29.7 s |
| `dpl_5mnid8nL3CqZoSzFGrauzEBy22q9` | `f1ceb05` | READY |

### To enable the workflow (owner, once)

Add three repo secrets:

```
VERCEL_TOKEN        # account token with project scope
VERCEL_ORG_ID       # team_qvzG1CpSTdXCeZwiaNcGIKoX
VERCEL_PROJECT_ID   # prj_RcscXXG3PqLSaxVnnca6zDr8GAKW
```

The workflow then installs with a frozen lockfile, deploys, and smoke-tests the
alias: `/`, `/browse`, and a non-existent listing must return **404, not 500** —
because a badge-rule regression shows up as a crash on a missing row, not as a
wrong colour.

## Env vars

Set on the project, plain text, all targets:

```
NEXT_PUBLIC_SUPABASE_URL
NEXT_PUBLIC_SUPABASE_ANON_KEY
```

Anon-publishable only. A service-role key in a browser bundle would make every RLS
policy decorative, so the build must never need one — and does not.

(`NEXT_PUBLIC_SUPABASE_ANON_KEY` was set with the wrong `type` on the first attempt,
which mangled the value and produced a broken build. Both vars are now `plain`.)

## Protection

`vercel.json`-level SSO protection is set to `all_except_custom_domains`. The site is
meant to be public — it is a marketplace — so this is the correct posture, and the
staging *database* is the thing that stays non-public.

## Verified live after the latest deploy

```
/                          200
/browse?vertical=rental    200
/listing/<missing-uuid>    404   (not 500)
```

plus: fixture listings render, the verified badge shows on the verified listing and
nowhere else, `ብር` renders with the embedded Ethiopic font (69,648 B, self-hosted —
no Google Fonts request at runtime), and `VRF-2026-000003` appears on the evidence
sheet with its verifier named.
