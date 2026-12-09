# The mobile shell — status

Date: 2026-12-05 · Tree at `2bb542b` + the green gate · Flutter 3.35.4 · Dart 3.9.2
(that is what the build box here could install; the authoring box used 3.38.1 —
worth fixing before anyone trusts this doc's Flutter version again)

Until now `apps/mobile` was a pure-Dart package: badge rule, money formatting, and
the offline outbox state machine, with **no shell and no screens**. Doc 04 schedules
the shell at W5–6; ADR 0005 sequenced the web read side first. This change builds
the shell.

This page records what exists, what is proven, and — the part that matters — what
does not.

---

## What is built

| Piece | Path | What it does |
|---|---|---|
| Shell | `lib/ui/app_shell.dart` | 5 tabs in doc 02's order: **Home · Search · Sell · Messages · Profile** |
| Home | `lib/ui/screens/home_screen.dart` | counts of listings/verified, the four verticals, newest listings |
| Browse | `lib/ui/screens/browse_screen.dart` | vertical chips, bottom-sheet filters (sub-city, max price, min lease, sort), empty state with a human exit |
| Detail + evidence | `lib/ui/screens/listing_detail_screen.dart` | the full 5-step evidence sheet, in the doc's order, never collapsing step 5 |
| Sell | `lib/ui/screens/sell_screen.dart` | validates like the server, enqueues to the outbox, never blocks on the network |
| Messages | `lib/ui/screens/messages_screen.dart` | says plainly that enquiries/threads are not built |
| Profile | `lib/ui/screens/profile_screen.dart` | honest sign-in state; the outbox is visible here |
| Badge | `lib/ui/verification_badge.dart` | the same 4-state seal as the web, non-colour redundancy intact |
| Read model | `lib/core/listing/listing_card.dart` | port of `listing.ts`: badge derived from evidence, `allInCost` returns null rather than guessing |
| Transport | `lib/core/listing/browse_repository.dart` | same REST endpoints and explicit column lists as the web; degrades honestly offline |
| Theme | `lib/ui/theme.dart` + `tokens.dart` | every colour/space/type value from the generated token file |

**Dependencies added: `http` only.** No Supabase SDK (five GETs over the same REST
endpoints the web uses keeps the query shape shared), no Drift yet (the outbox is
still in-memory — see *Not built*), no `intl` (the money formatter is already the
shared one).

## What is proven

### Pure Dart — runs in CI with no Flutter, no emulator

**53 tests pass** under `bash tool/check.sh` with only the Dart SDK on PATH, which is
what the `mobile` CI job provides:

| Suite | Count | What it pins |
|---|---|---|
| `test/badge_rule_test.dart` | 16 | the 11 shared badge cases, ported case-for-case from the web |
| `test/outbox_test.dart` | 12 | idempotent client ids, per-entity ordering, rejected vs stalled, reconnect reset |
| `test/listing_card_test.dart` | 18 | the read model against staging-shaped rows: numeric-as-string, microseconds, null refs |
| `test/parity_test.dart` | 7 | full pipeline on real staging rows; all four badge states reachable; wire names |
| `test/green_is_seal_only_test.dart` | 1 | **source gate**: `verifiedGreen` may be referenced only from `verification_badge.dart`, the tibeb yarns only from `chrome.dart` |

`test/listing_card_test.dart` **caught a real divergence** during this work: the
parser pre-filtered evidence whose reference didn't match the listing's, collapsing
"the evidence belongs to a different verification" into "there is no evidence". Both
are unverified, but only one tells the truth. Fixed by letting `reconcileBadge` do
the comparison, as the web does.

The green gate is the phone's `check-web-tokens.mjs`, and it exists because the web
gate had a hole: it matched the hex and the token name but not `var(--verified-green)`,
so a stylesheet could use green while the gate printed "green is badge-only". The
Dart version is checked in both directions — injecting `WolloNetTokens.verifiedGreen`
into `app_shell.dart` makes `tool/check.sh` fail and name the file; removing it goes
green. It is listed explicitly in `tool/check.sh`'s suite loop, because a rule that
lives in a file nobody runs is a wish.

### Against the live staging API

`test/browse_live_test.dart` sends the same anon-key requests the app sends and
asserts on the response. Run with credentials, it passed 5/5:

- anon sees exactly **3 active** listings (drafts invisible);
- the two verified rentals carry evidence naming **Hanna Tesfaye**;
- the Tier B goods row is unverified with **no all-in line**;
- the verified flat reproduces the web's all-in total exactly: **48,800 ብር**
  (3 × 12,000 advance + 12,000 deposit + 800 utilities);
- the evidence sheet carries checklist, limitations, and both dates;
- a nonexistent id returns null, not an exception.

Without credentials the suite skips rather than fails, so CI stays green.

### Widgets — `flutter test`, headless

**10 widget tests pass**: five tabs in order with Sell in the middle; switching to
Sell shows the form; Sell enqueues a valid listing into the outbox with the right
payload; an invalid listing is refused with an Amharic sentence and queues nothing;
the badge renders unverified/expired/verified correctly; a card shows price, unit and
all-in; a Tier B card has no all-in line.

### Screenshots

`docs/screenshots/` — rendered from the real widgets with real staging-shaped data
and real fonts (DejaVu for Latin, Noto Sans Ethiopic for Amharic, MaterialIcons).
The harness is `test/render_screens_test.dart`; it caught two layout bugs no unit
test did: the seal's label running into the verifier's name with no gap, and `±`
being dropped when the theme was pointed at a single family.

## What is NOT built, and is not claimed

- **No persistence.** The outbox is in memory: killing the app loses queued writes.
  Drift/SQLite is the next change, and it is the one that makes the offline promise
  real. Until then the Sell screen's "it will post when you are back on" is a UI
  statement with no durability behind it, and the copy should be read that way.
- **No sync loop.** Nothing drains the outbox. `SendOutcome` has no caller; there is
  no retry timer, no connectivity listener, no POST.
- **No sign-in.** OTP is deferred on the web too; Profile says so instead of showing
  a dead button.
- **No enquiries/messages.** The tab exists because a 5-tab bar with a hole would be
  a worse lie; the screen says what is missing.
- **No photos.** Matches the web's v1 decision.
- **No release build, no store listing, no signing.** `flutter build apk` has not
  been run; CI does not build an artifact.
- **No offline read cache.** A dead zone shows the offline banner, not yesterday's
  listings.

## How to run it

```bash
cd apps/mobile
flutter pub get
flutter test test/widget_shell_test.dart           # widgets
flutter test test/render_screens_test.dart         # writes docs/screenshots/
bash tool/check.sh                                 # pure Dart, what CI runs

# against staging (reads only; anon key, RLS-enforced)
SUPABASE_URL=... SUPABASE_ANON_KEY=... dart run test/browse_live_test.dart

# on a device
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

With no `--dart-define`, the app still runs: every screen renders and the browse
surfaces show an honest "not configured" state.

## What I would build next, in order

1. **Drift persistence for the outbox**, then the sync loop that drains it. This is
   the whole reason the app is native; everything else is a shop window.
2. **Sign-in (OTP)** — the phone is where a seller will actually be, and both the
   web's `/my` and the phone's own-listings screen wait on it.
3. **Photos** — a rental without one is hard to let; this is a documented deviation
   from doc 02, not a preference.
