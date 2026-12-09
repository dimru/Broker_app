# WolloNet mobile

The phone app. One screen so far: **browse**.

## Layout

| Path | What |
|---|---|
| `lib/core/badge/badge_rule.dart` | the badge rule, ported from the web; no Flutter import so it tests on plain Dart |
| `lib/core/outbox/outbox.dart` | the offline write queue's state machine; tested, not yet wired to a screen |
| `lib/core/money/etb.dart` | birr formatting, Amharic and English |
| `lib/core/listings/` | the listing model and the browse source |
| `lib/core/theme/tokens.dart` | **generated** from `packages/tokens/tokens.json` — do not hand-edit |
| `lib/core/theme/spacing.dart` | const spacing, pinned to the generated scale by a test |
| `lib/ui/` | the shell: theme, woven band, seal, listing card, browse screen |

## Run

```bash
export PATH=/home/user/flutter/bin:$PATH   # or wherever the SDK is
flutter pub get
flutter analyze
bash tool/check.sh                          # pure-Dart suites, no Flutter needed
flutter run -d chrome                       # or: flutter build web --release
```

## Rules this app shares with the web

- **Green means verified.** `WolloNetTokens.verifiedGreen` appears in exactly one
  file, `lib/ui/badge.dart`, and `test/green_is_seal_only_test.dart` fails the
  build if that stops being true.
- **The tibeb yarns are decoration only.** Same gate.
- **The all-in line is Tier A only.** `formatAllIn` throws on Tier B rather than
  letting a card imply a guarantee nobody made.
- **No surface serves stale data as live.** The browse screen shows a notice while
  its rows are a captured snapshot.

## Not built yet

Live fetch, listing detail, search, the sell flow, the seller's own listings (the
web's `/my` has no phone equivalent), and the outbox wired to any screen. No
Ethiopic font is bundled; the device's is used. Docs:
`docs/gate-4-mobile-shell.md`.
