# Architecture status

**Date:** 2026-12-08 · **HEAD:** `a5fbcf3` + this commit
**Live:** https://wollonet-web.vercel.app (`dpl_67Fw4…`, `a5fbcf3`) · **DB:** `qgvbuhmxbcbetymhwyyf` (staging, ADR 0005)

A single page that answers "where are we" without reading five status docs. Every
claim below was checked against the repo or the live database on the date above.
Where a claim could not be checked, it says so instead of guessing.

---

## 1. The layers, and how much of each is real

| Layer | State | Evidence |
|---|---|---|
| **Postgres schema** | 11 migrations, applied | 5 app tables (+`spatial_ref_sys` from PostGIS), 5 enums, 9 RLS policies, 21 app indexes |
| **RLS / authz** | Enforced and tested | 117 pgTAP assertions; 9 policies verified equal to the repo's; anon sees exactly the active set |
| **RPC surface** | 5 trust functions, all `security definer` | `issue_verification`, `expire_verification`, `publish_listing`, `write_audit`, `sweep_expired_verifications` |
| **Scheduled jobs** | **1** (new) | `wollonet-expire-verifications`, `*/15 * * * *`, verified present in `cron.job` |
| **Web (public)** | Live; one write surface | 4 routes: home, browse, listing + evidence sheet, sell |
| **Ops console** | Built, **not deployed** | 2 routes; blocked on Gate 2 sign-in by design |
| **Edge functions** | 1, unwired | `send-sms` — `SMSHUB_API_KEY` deliberately blank (Gate 2 accepted risk) |
| **Mobile** | **Shell built, not shipped** | 5-tab shell, browse/detail/evidence/sell/profile screens; read model + REST transport; 53 pure-Dart + 10 widget tests; in-memory outbox (no persistence yet) |
| **Media storage** | **None** | R2 not provisioned; no image upload anywhere |
| **Search** | Postgres FTS only | `search_vector`, `pg_trgm`, `postgis` present; no Meilisearch |

## 2. What actually works end to end

One path, and it is the one that matters: **a verified listing renders with its
seal, and the seal opens its evidence.**

`listings` → RLS (`listings_public_active`) → `attachBadges()` → `reconcileBadge()`
against the evidence row → `VerificationBadge` → evidence sheet (five doc-mandated
steps). Tested at the rule level (web + mobile parity), at the render level
(Playwright), and at the database level (RLS + triggers).

## 3. What is built but cannot be used

- **Ops console.** Exists, works against staging, and deliberately not deployed —
  it takes an access token from a form field. Doc 05 puts `ops.*` behind Cloudflare
  Access + hardware key. Blocked on Gate 2.
- **`send-sms`.** Complete with provider adapters, segment budgeting and signature
  verification; 22 tests. Cannot send because the key is blank. Blocked on owner.
- **The offline outbox.** State machine complete and tested in Dart. Nothing
  persists it yet — that needs Drift/SQLite and the app shell.

## 4. What is not built at all

Ranked by what blocks the product rather than by effort:

1. **Sign-in.** No auth surface exists, so nothing a signed-in user does can be
   done — including saving the sell flow's draft. Blocked only on the SMS key.
2. **Enquiries / inbox.** `sendEnquiry` exists as an outbox *kind* and nothing else.
   No table, no SLA timer, no WhatsApp thread. Doc 02's J1 journey ends here.
3. **Auth on the web.** No sign-in UI. Supabase auth is configured; no surface uses
   it.
4. **Media.** No upload, no storage, no CDN. Listings are text and price only.
5. **Mobile shell.** See §6.
6. **Notifications.** FCM/APNs, Resend, WhatsApp Cloud — all unprovisioned.

## 5. Fixed today: expiry had no scheduled enforcement

Doc 04 §5.2: *"Expiry enforced three ways, deliberately redundant: write-time
constraint · nightly pg_cron flips + re-tiers listings · read-time UI render rule so
stale badge never shows even if cron lags."*

Audited against staging: **one and a half of the three existed.**

- **write-time — present.** `trg_live_verification` refuses an expired badge, and
  `badge_fields_verify_first` bounds it structurally.
- **scheduled — ABSENT.** `pg_cron` was installed; `cron.job` was **empty**. Nothing
  was ever scheduled. Migration 0001's `NOTICE` said "scheduling deferred to
  migration 0009"; 0009 turned out to be identity, and nothing picked the task up.
- **read-time — present but bounded.** `reconcileBadge()` runs against the render
  clock, but browse and home carry `revalidate = 60`, so a lapsed seal could be
  *served* for up to a minute.

Reproduced on staging before the fix, and again after: a Tier A listing stayed
`status = 'active'` carrying a full seal while its evidence had expired. The next
render would have greyed the seal — but the row never left the active set, which
D-003 forbids in as many words: a lapsed Tier A listing *"moves to 'expired' …
never left live behind a stale badge."* It would have sat in browse forever,
ranked beside genuinely verified listings, with the ops queue blind to it.

Nothing was burning in production: staging has 0 lapsed rows today, because every
fixture expires in March 2027. The seam was latent. That is the worst kind — it
would have opened on the first real listing to reach its expiry date, in March,
with no one watching.

**Fix (migration 0011 + 11 new assertions):**

- `sweep_expired_verifications()` — a narrow system wrapper around the existing
  `expire_verification(null)`, which already did the correct transition. Not
  granted to `anon` or `authenticated`; a signed-in non-staff caller is refused, so
  a customer cannot trigger a marketplace-wide sweep.
- A real `cron.schedule('wollonet-expire-verifications', '*/15 * * * *')`.

**Deviation from doc 04, recorded rather than silent:** the doc says *nightly*;
this runs **every 15 minutes**. A nightly sweep allows a badge to outlive its
evidence by up to 24 hours, which fails the product promise even while satisfying
the document. The sweep is one indexed update over a partial index that usually
touches zero rows, so the cost is negligible and the exposure drops to 15 minutes.

## 6. Mobile

`apps/mobile` now has a **shell**: five tabs (Home · Search · Sell · Messages ·
Profile), browse with filters, listing detail with the full five-step evidence
sheet, a sell form that enqueues to the outbox, and an honest profile screen.

The trust logic that must not diverge is still pure Dart and still runs in CI with
no Flutter and no emulator: **53 tests** (badge 16, outbox 12, read model 18,
parity 7) plus a live suite against staging that skips without credentials. The
widgets add **10 more** under `flutter test`, headless.

**What the shell does not have:** no persistence — the outbox is in memory, so a
killed app loses queued writes; no sync loop (nothing drains the outbox); no
sign-in; no enquiries; no release build, signing, or store listing. The offline
promise the Sell screen makes is a UI statement until Drift lands, and it is
described that way in `docs/mobile-shell-status.md`.

## 7. The architectural risks that are still open

Ordered by how much they would hurt:

1. **Writes have never run against the real database.** Every RPC is tested
   locally against a shim that imitates Supabase's `auth.uid()`. Nothing has
   exercised `issue_verification` or `publish_listing` on staging with a real
   session — and as of today staging **cannot mint one**: email signup returns no
   session (`mailer_autoconfirm` off, email limit exhausted), phone signup fails at
   the provider step (`sms_provider` null), and service-role cannot write an owned
   row. The first sell-flow request will be the first real write.
2. **`apps/ops` holds an access token in a form field.** Fine for a laptop,
   unacceptable for a deployed console. Gate 2.
3. **The web's data path is anon-only by design.** Good for RLS discipline; it also
   means no surface exists yet for anything a signed-in user can do.
4. **No storage provisioned.** Media is a hard dependency of a listings product and
   nothing is ready for it.
5. **A green deploy run can deploy nothing.** `VERCEL_TOKEN` is unset, so the
   workflow's deploy step is skipped while the job reports success; and Vercel's Git
   integration is disabled for this project, so a push builds nothing either. This
   shipped `a5fbcf3` to `main` while production served `16bc271`. Full account and
   the owner-side fix in `docs/gate-3-deploy.md`; the step now warns instead of
   whispering.
6. **Single environment.** Staging and prod are the same project. Doc 05 calls for
   a second; there is one.

## 8. Suggested order from here

Not a promise, a recommendation with reasons:

1. **Sign-in (phone OTP)** — the single blocker under everything else, including
   the sell flow that now exists and cannot save.
2. **Prove the write path** the moment a session is possible.
3. **Photos** — deferred deliberately; revisit before soft launch.
4. **Enquiries** — a listing still produces no contact.
5. **Mobile shell**, once there is a write path worth putting offline.
