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

---

## 2026-12-08 · a green deploy run that deployed nothing

`a5fbcf3` reached `main` with CI green and a **successful** `deploy-web` run, and
`wollonet-web.vercel.app` kept serving `16bc271`. The sell flow was 404 in the
browser while every check was green.

Two independent causes, both worth recording because either alone would have been
survivable:

1. **`VERCEL_TOKEN` is not set as a repo secret.** The workflow's credentials gate
   is `READY = secrets.VERCEL_TOKEN != ''`; with it false the deploy step is
   *skipped*, not failed, and the job still concludes `success`. The step that says
   so was a `::notice::`, which does not appear on the run summary. Changed to
   `::warning::` — still non-fatal for forks, now visible.
2. **Vercel's own Git integration does not deploy this project.** The project has
   `gitProviderOptions.createDeployments = "disabled"`, so a push builds nothing.
   The Git metadata on the older deploys came from *manual* deployments made with a
   token, which is why they looked like push-triggered builds.

**How the deploy actually got done this time:** the Vercel connector's
`create_deployment` with `git_source` (repo `1484649148`, ref `main`) →
`dpl_67Fw4BgZYoVp4QaJKDiSefsqyRLA`, READY and PROMOTED in 15 s, alias assigned.
Verified live: `/`, `/browse`, `/sell` and a listing all 200, and the sell form
driven in Chromium against production with zero console errors.

**The standing rule until this is fixed properly:** a push is not a deploy. After
any web change, either

- `workflow_dispatch` `deploy-web` *and set the three secrets first*, or
- deploy through the Vercel connector and then check the alias.

**The fix that is not done, and why:** setting `VERCEL_TOKEN` requires a token
value, and `CREDENTIALS.txt` holds only a GitHub token. A Vercel access token is an
owner action — create one at vercel.com/account/tokens, then:

```
gh secret set VERCEL_TOKEN      --repo dimru/Broker_app
gh secret set VERCEL_ORG_ID     --repo dimru/Broker_app   # team_qvzG1CpSTdXCeZwiaNcGIKoX
gh secret set VERCEL_PROJECT_ID --repo dimru/Broker_app   # prj_RcscXXG3PqLSaxVnnca6zDr8GAKW
```

Until then, the connector is the reliable path and this document says so.


---

## 2026-12-05 · this workflow skips, so deploys are CLI/connector

Confirmed from the live project: `gitProviderOptions.createDeployments` is
`"disabled"` and the repo has no `VERCEL_TOKEN` secret, so **pushing to main does
not deploy anything and `deploy-web` reports success while doing nothing** — the
exact failure mode `4656c5e` was written about. Deployments are therefore made
explicitly (`vercel deploy --prod`, or the connector's create_deployment with a
git_source ref), and the only trustworthy signal is production itself:
`curl -s -o /dev/null -w '%{http_code}' https://wollonet-web.vercel.app/my`.

The workflow's smoke test is also too thin for this: it checks `/`, `/browse` and
a missing listing, all of which passed while `/my` was still 404 on prod. Adding
`/my` to that loop is the smallest fix that would have caught it.
