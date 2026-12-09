# Gate 4 · the mobile shell

Date: 2026-12-05 · HEAD `f8dbcf2` + this work · preview port **43637**

The mobile app was a core with no surface: badge rule, outbox, money format and
tokens all existed and were tested, and nothing drew a pixel. This adds the first
screen — **browse** — and the machinery that makes it buildable and previewable.
This page records what is proven and, more importantly, what is not.

---

## What was broken, and what repaired it

| Problem | Why it blocked | Fix |
|---|---|---|
| No Flutter SDK on the machine | nothing could compile or preview | Flutter 3.35.4 stable installed at `/home/user/flutter` |
| `pubspec.yaml` had `dependencies: {}` | `tokens.dart` imports `package:flutter/widgets.dart`, so even analysis failed | `flutter: sdk: flutter` added — the only runtime dependency |
| No `main.dart`, no `lib/ui/` | the app had no entry point | shell written: theme, tibeb band, seal, listing card, browse screen |
| No web target | nothing to serve on a port | `flutter create --platforms=web` scaffolded `web/` without touching the curated pubspec |
| `WolloNetTokens.space` is a `List` | `list[4]` is not a constant expression, so no `const` layout was possible | `lib/core/theme/spacing.dart` with `Sp` constants, **pinned to the generated list by a test** |

## What is built

| Piece | Path | What it does |
|---|---|---|
| Entry point | `lib/main.dart` | `MaterialApp`, one screen, no bundle identifier noise |
| Theme | `lib/ui/theme.dart` | Amharic-first type scale built on the generated tokens |
| Woven band | `lib/ui/tibeb_band.dart` | the three tibeb yarns, drawn not shipped, decoration only |
| Seal | `lib/ui/badge.dart` | takes a `BadgeState` **and nothing else** — no code path hands it a colour |
| Listing card | `lib/ui/listing_card.dart` | seal on the title line; all-in line only for Tier A |
| Browse screen | `lib/ui/browse_screen.dart` | Amharic vertical tabs, honest snapshot notice, empty state |
| Listing model | `lib/core/listings/listing.dart` | parses the exact PostgREST row shape, badge join included |
| Source | `lib/core/listings/browse_source.dart` | the three real staging rows, captured 2026-12-09 |

## Proven

### The badge rule agrees with the database
Run against the **actual rows** from `qgvbuhmxbcbetymhwyyf` (query recorded below):

| Listing | Expected | `reconcileBadge` said |
|---|---|---|
| 3-bedroom flat, Alem Tena (Tier A, VRF-2026-000003) | verified | **verified** |
| 1-bedroom, Yeka hills (Tier A, VRF-2026-000004) | verified | **verified** |
| Samsung fridge, 320L (Tier B, no verification) | unverified | **unverified** (`no_evidence`) |

So the phone and the web agree on the same three rows — the cross-surface trust
bug this product cannot afford is not present.

### The shell renders and behaves (Chromium, 412×915, Flutter web release build)
- Browse renders all three rows with correct Amharic, prices (`12,000 ብር`), the
  Tier A `± ጠቅላላ 48,000 ብር ቅድሚያ` line, and **no** all-in line on the Tier B fridge.
- Two green seals, one grey `ያልተረጋገጠ` — matching the database, not the title text.
- Tapping **ኪራይ** filters to the two rentals and drops the fridge.
- Tapping **ተሽከርካሪ** shows the Amharic empty state.
- Zero page errors in any run.

Screens: `screens/mobile-browse.png`, `screens/tab-rental.png`,
`screens/tab-vehicle.png`.

### A gate that can fail
`test/green_is_seal_only_test.dart` enforces in source that
`WolloNetTokens.verifiedGreen` is referenced **only** from `lib/ui/badge.dart`, and
the tibeb yarns only from the decorative band — the phone's version of
`check-web-tokens.mjs`. Deliberately verified in both directions: injecting green
into the snapshot dot makes it exit 1 and name the file; restoring it goes green.

`test/spacing_test.dart` pins `Sp.scale` to the generated `WolloNetTokens.space`.

## Not proven, and not claimed

- **The rows are a captured snapshot, not a live fetch.** `BrowseSource` says so on
  the data (`isSnapshot: true`) and the screen says so on screen
  (`የተቀመጡ ዝርዝሮች · ቀጥታ ግንኙነት ገና አልተያዘም`). There is no HTTP client and no anon key
  in the app yet — that is the next change.
- **No detail page, no search, no sell form, no seller's own listings.** Browse is
  the only screen. The web's `/my` has no phone equivalent.
- **The outbox is not wired to anything.** It is tested; no screen uses it.
- **No Ethiopic font is bundled.** The phone uses the device's; Android renders
  Amharic correctly, but this is not the same as the web's bundled faces.
- **Not on a phone.** No Android SDK, no emulator, no device in this environment —
  the artefact is a Flutter **web** build served on 43637. It is the same Dart and
  the same widgets, and it is not proof of an Android build.
- **Not of web parity.** The site has the smoke plate, the seal animation and four
  routes; the phone has one screen with static rows.

## The query the snapshot came from

```sql
select l.id, l.title, l.price_etb, l.sub_city, l.vertical, l.tier,
       l.attributes, l.verification_ref, l.verified_at,
       l.verification_expires_at,
       v.status as ev_status, v.assigned_to_name_snapshot,
       v.performed_at, v.expires_at, v.reference_no, v.type as ev_type
from public.listings l
left join public.verifications v on v.reference_no = l.verification_ref
where l.status = 'active'
order by l.price_etb desc;
```

## How to run it

```bash
# once
export PATH=/home/user/flutter/bin:$PATH
cd apps/mobile && flutter pub get

# analyse + pure-Dart suites (no Flutter toolchain needed for the suites)
flutter analyze
bash tool/check.sh

# the preview
flutter build web --release --no-shake-icons
cd build/web && python3 -m http.server 43637 --bind 0.0.0.0
```

`Sp` note: the token file exposes spacing as a `List<double>`, so `Sp` exists to
make layout `const`-able. `test/spacing_test.dart` reads `tokens.dart` as **text**
rather than importing it — importing it pulls in `dart:ui`, which does not exist
outside a Flutter engine, and `tool/check.sh` has to keep running on plain `dart`.
