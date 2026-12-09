#!/usr/bin/env bash
# Run the mobile suites.
#
# Two kinds of test live here and they need different runners:
#
#   · pure-Dart suites (badge rule, money, outbox, read model, parity) run with
#     `dart run` — no Flutter, no device, no emulator. That is what CI has, and it
#     is why the trust logic was built as plain Dart.
#   · widget suites need `flutter test`, which builds a headless Flutter binary.
#     They are skipped, not failed, when Flutter is absent: a machine with only the
#     Dart SDK can still verify every trust invariant.
#
# `dart test` has a snapshot-cache bug in the container this repo was developed in
# (it cannot rename its incremental snapshot), and the directory name contains
# braces, which breaks path handling in the runner. Executing the test files
# directly avoids both and exercises exactly the same code.
set -euo pipefail
cd "$(dirname "$0")/.."

DART=""
for candidate in "$(command -v dart || true)" "../.tooling/dart-sdk/bin/dart" "../../.tooling/dart-sdk/bin/dart"; do
  if [[ -n "$candidate" && -x "$candidate" ]]; then DART="$candidate"; break; fi
done
if [[ -z "$DART" ]]; then
  echo "dart not found on PATH. Install the Dart SDK, or run this in the CI image." >&2
  exit 127
fi

"$DART" pub get >/dev/null 2>&1 || true

status=0

echo "── pure Dart suites (no Flutter needed)"
# green_is_seal_only_test is here on purpose: it is the phone's version of
# check-web-tokens.mjs. A rule that lives in a file nobody runs is a wish.
for f in test/badge_rule_test.dart test/outbox_test.dart test/listing_card_test.dart test/parity_test.dart test/green_is_seal_only_test.dart; do
  echo "── $f"
  if ! "$DART" run "$f"; then status=1; fi
done

# The live suite needs staging credentials. It skips itself when they are absent;
# pass SUPABASE_URL and SUPABASE_ANON_KEY to actually exercise the API.
echo "── test/browse_live_test.dart (skips without SUPABASE_URL/ANON_KEY)"
if ! "$DART" run test/browse_live_test.dart; then status=1; fi

FLUTTER="$(command -v flutter || true)"
if [[ -n "$FLUTTER" ]]; then
  echo "── widget suites (flutter test)"
  if ! "$FLUTTER" test test/widget_shell_test.dart test/glyph_parser_test.dart; then status=1; fi
else
  echo "── widget suites skipped: flutter not on PATH"
fi

if [[ $status -eq 0 ]]; then
  echo "✓ mobile: all suites passed"
else
  echo "✗ mobile: failures above" >&2
fi
exit $status
