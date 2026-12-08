# wollonet_mobile

WolloNet for the phone. Amharic-first, offline-capable, built around one claim: a
green seal opens its evidence — who checked it, when, and what they did **not**
check.

Not the website shrunk (doc 02). The web leads with a hero because it is read at a
desk; the phone leads with what is verified near you, because it is opened in a
hand on a slow connection.

## Layout

```
lib/
  core/                 pure Dart — runs with `dart` alone, no Flutter
    badge/badge_rule.dart      the badge rule, ported case-for-case from the web
    money/etb.dart             ብር formatting; refuses to render a Tier B all-in line
    outbox/outbox.dart         the offline write state machine
    listing/listing_card.dart  the read model (badge derived from evidence)
    listing/browse_repository.dart  REST transport, same endpoints as the web
  ui/                   Flutter
    app_shell.dart             5 tabs: Home · Search · Sell · Messages · Profile
    verification_badge.dart    the protected component
    listing_card.dart, chrome.dart, theme.dart
    screens/                   home, browse, detail+evidence, sell, messages, profile
```

## Run

```bash
flutter pub get
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

With no defines the app still runs; browse shows an honest "not configured" state
rather than fixtures.

## Test

```bash
bash tool/check.sh        # what CI runs: pure Dart only, no Flutter needed
flutter test test/widget_shell_test.dart
flutter test test/render_screens_test.dart   # writes docs/screenshots/
```

`tool/check.sh` deliberately runs the trust logic with `dart` alone so a machine
with no emulator can still prove the phone and the web agree about a seal.

## What is not here yet

No persistence (the outbox is in memory), no sync loop, no sign-in, no enquiries, no
photos, no release build. `docs/mobile-shell-status.md` at the repo root lists these
precisely, with the evidence for everything that *is* claimed.
