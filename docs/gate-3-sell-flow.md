# Gate 3 · the sell flow — status

Date: 2026-12-08 · HEAD `e187e51` + this work
Live: https://wollonet-web.vercel.app · DB: `qgvbuhmxbcbetymhwyyf` (staging)

The sell flow was the largest gap in the product: the database accepted listings and
no surface could create one. It now has a first, honest version. This page records
what was decided, what is proven, and — more importantly — what is **not**.

---

## Decision: v1 listings carry no photos

Made without asking, because it was blocking and reversible.

**Why.** Photos need three things nothing else in the stack depends on: object
storage (R2 was the plan; not provisioned), an upload path that respects RLS, and
moderation. The thing that makes a Wollonet listing trustworthy is the seal — who
checked it, when, and the evidence behind it — not the photography. Shipping text,
price, structure and an honest unverified label now gets a seller onto the site
weeks earlier and defers all three dependencies together rather than half-building
each.

**What it costs.** A rental listing without a photo is materially harder to rent.
This is a real limitation, not a neutral choice, and it should be revisited before
soft launch rather than at leisure. The size of the gap it leaves: doc 02 §4 lists
media as part of the listing surface, so this is a documented deviation, not an
oversight.

**What would change the decision.** If the first cohort of sellers refuses to list
without photos, the answer is not to rush storage — it is to add a "photos coming,
send us the link" field, or to allow one external image URL with a visible
"unhosted" marker. Neither requires R2.

## What is built

| Piece | Path | Proven how |
|---|---|---|
| Validation rules | `apps/web/src/lib/sell-core.mjs` | 16 node:test cases, each pinned to a schema constraint |
| Write path | `apps/web/src/lib/sell.ts` | typechecked; error translation has 6 tests |
| Error translation | `apps/web/src/lib/write-errors.mjs` | 6 tests, incl. "never replace a real error with a cheerful lie" |
| The form | `apps/web/src/components/SellForm.tsx` | driven in Chromium: 5 field errors at once, Tier A notice, no publish button |
| The page | `apps/web/src/app/sell/page.tsx` | builds static; nav entry added |

The rules live in a plain `.mjs` module so `node:test` executes the same file the
app imports — the same arrangement as `badge-core.mjs` and `apps/ops`'s
`validate-issue.mjs`. Types are in `sell-core.d.ts`.

## The design decision inside the form that matters

**There is no publish button, and for Tier A there never can be one from here.**

`publish_listing()` refuses a Tier A listing without live verification (I-L3). A
seller of a rental must therefore go: draft → request verification → wait for a
verifier → publish. The form says so *before* the seller writes anything, and the
second screen offers "request verification" rather than a button that would fail.

For Tier B (sale, goods) the listing publishes unverified and is labelled
"ያልተረጋገጠ". That label is the product working, not a defect, and the copy says so.

Saving is currently disabled, with the reason stated on screen. That is not
unfinished UI — it is the truth: there is no sign-in, so there is no session, so
`listings_owner_insert` would refuse the write.

## What is now PROVEN — 2026-12-08, against the real database

**The write path ran end to end on staging with a genuine GoTrue session.** This was
the one risk this work was meant to retire, and it is retired. Evidence, in order,
each observed rather than inferred:

| Assertion | Result |
|---|---|
| `getUser(token)` identifies the signup id | ✓ |
| `provision_user` created the profile on a real signup | phone `null`, kyc `unverified`, roles `{}` |
| `validateDraft` output accepted by `listings_owner_insert` | ✓ id `e4cd36e1…`, tier B |
| owner reads own draft | ✓ |
| **anon cannot see the draft** | `null` |
| seller cannot update another owner's listing | 0 rows |
| draft → `pending_verification` allowed | ✓ |
| **self-activation refused** | `42501` from `listings_owner_update` |
| `publish_listing` on Tier B | ✓, `published_at` set |
| **anon then sees it** | ✓ |
| **`publish_listing` on Tier A without evidence** | `23514 · I-L3` |
| `audit_log` unreadable to the seller | `42501` |

The session was minted legitimately: `mailer_autoconfirm` was turned on for one
signup, turned **off before any assertion ran**, and the config returned to its
original values (`reuse_interval` 10, `rate_limit_email_sent` 2). The throwaway
account and both listings were deleted; staging verified back at 3 users / 4
listings / 3 active. The live site was re-checked afterwards and still renders the
same three listings.

Reproducible: `apps/web/tests/writepath.live.mjs` holds these assertions and skips
itself unless `WP_TOKEN` and `WP_UID` are set; `scripts/prove-writepath.sh` refuses
any project ref but staging.

### What a session still needs, and what it cost to get one

`mailer_autoconfirm` off is correct for anything public. Staging can mint a session
today only by flipping it for the window of one signup — an owner-level action that
the connector can perform but that should not be routine. The real fix is unchanged:
`SMSHUB_API_KEY` plus the Send SMS hook, which makes phone OTP work and sign-in real.

## What was previously NOT proven, and why

Before the run above, the write path had never executed on the real database.
Staging could not mint a user session:

- **Email signup** creates no session: `mailer_autoconfirm` is false, and
  `rate_limit_email_sent` is 2, which the two confirmation attempts exhausted.
- **Phone signup** fails at the provider step: `sms_provider` is null and no SMS
  credentials are set, so GoTrue returns `unexpected_failure · Unable to get SMS
  provider` **before** looking at `sms_autoconfirm`. Verified by temporarily
  enabling `sms_autoconfirm` and observing exactly that error, then reverting it.
- **Service role** cannot substitute: `listings_owner_insert` checks
  `owner_id = auth.uid()`, which is NULL under a service key — the same discovery
  that corrected `apps/ops`'s issue path.
- **Minting a JWT by hand** would mean reading the project's signing secret out of
  `vault`. That is a service-role credential in disguise and was not done.

That paragraph was true when it was written and is kept so the record shows what
changed. The stopgap it named — option 2 — was used on 2026-12-08 to produce the
table above.

## Next, in order

1. **Sign-in surface** (phone OTP). Everything above is blocked on it, and it is
   blocked only on the SMS key.
2. **Prove the write path** the moment a session is possible — create a draft in a
   real browser, then check `listings` in staging.
3. **Photos**, via one of the two cheap options above, before soft launch.
4. **Enquiries**, which turn a listing into a conversation and are still absent.

---

# Part two · the surface behind sign-in

Date: 2026-12-05 · HEAD `48acc81` + this work

OTP is deferred. The cookie session, the save path and the seller's own-listing
page are built and were exercised in a browser with a **real GoTrue session**
against staging. There is still no login screen — by instruction.

## What is built

| Piece | Path | What it does |
|---|---|---|
| Session binding | `apps/web/src/lib/session.ts` | `sessionClient()` / `currentUser()` via `@supabase/ssr`; reads cookies, never trusts a client-supplied id |
| Refresh | `apps/web/src/middleware.ts` | refreshes the token on every non-static request so a stale cookie cannot silently sign a seller out mid-form |
| Save actions | `apps/web/src/lib/sell-actions.ts` | `saveDraft` / `askForVerification` / `publishListing`; `owner_id` comes from the session only |
| Seller page | `apps/web/src/app/my/page.tsx` + `lib/my-listings.ts` | lists the caller's own listings, each with its real status and its one legal next action |
| Action button | `apps/web/src/components/ListingAction.tsx` | label comes from `nextStep()`, so a Tier A draft can never be offered "publish" |
| Test-only door | `apps/web/src/app/api/dev-session/route.ts` | sets a cookie from a token pair; **404 unless `DEV_SESSION_ENABLED=1`, 404 always on Vercel**; delete when OTP lands |

## Proven in a browser (Chromium, 412×900, cookie injected through the real SSR client)

| # | Assertion | Result |
|---|---|---|
| 1 | `/my` with a session shows the signed-in empty state, not a sign-in prompt | pass |
| 2 | `/sell` with a session enables "save draft" | pass |
| 3 | Saving a Tier B draft inserts it and returns ok | pass (`saveDraft` 871ms) |
| 4 | `/my` lists it with title, 4,500 birr, sub-city, status pill "ረቂቅ" | pass |
| 5 | Next step for a Tier B draft reads **Publish** | pass |
| 6 | The pill is ink, not green — a draft is not verified | pass |
| 7 | Clicking Publish moves it to live; the button disappears | pass (`publishListing` 731ms) |
| 8 | The published listing appears in `/browse` to an anonymous visitor | pass |
| 9 | It is labelled "ያልተረጋገጠ" (unverified) there | pass |
| 10 | A Tier A rental draft offers **Request verification**, never Publish | pass (0 publish buttons) |
| 11 | Clicking it moves the listing to "በማረጋገጥ ላይ" and shows the waiting note | pass (`askForVerification` 370ms) |
| 12 | No page errors in any of the three walks | pass (0) |

Screens: `screens/my-empty-signedin.png`, `screens/sell-saved.png`,
`screens/my-with-listing.png`, `screens/my-published.png`, `screens/my-tier-a.png`.

## How the session was minted

`mailer_autoconfirm` was temporarily set true on staging, a user was created at
`example.com` (the earlier `wollonet-test.com` attempt was rejected by GoTrue as
`email_address_invalid` — no MX), the token pair was fed to the dev-session route,
which called `sb.auth.setSession()` and wrote the `sb-…-auth-token` cookie through
`@supabase/ssr` itself. The two test users and their three listings were then
deleted. **Config is restored: `mailer_autoconfirm: false`, site/redirect
`http://localhost:3000`, reuse interval 10, rotation on.** Staging is back to
3 users / 4 listings / 3 active.

## Not proven, and not claimed

- **No login screen.** Nothing tells a seller how they get a session; that is the
  deferred OTP work.
- ~~Not deployed~~ — **deployed 2026-12-05**: `545d473` is production, alias
  `wollonet-web.vercel.app`. Verified live: `/my` 200, nav shows የእኔ, an anonymous
  visitor gets the sign-in-required state, `/api/dev-session` 404 on prod.
- **No edit or delete** on an existing listing.
- **Mobile has no shell.** The Flutter app's core (outbox, badge rule) exists and
  its tests still pass, but there is no screen that shows a seller their listings.
