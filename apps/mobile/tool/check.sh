#!/usr/bin/env bash
# Run the mobile suites.
#
# Deliberately does NOT require Flutter. Everything here is pure Dart so it runs on
# any CI box — including one with no Android SDK and no emulator, which is the only
# kind this project has. The Flutter-dependent parts (widgets, the shell) get their
# own job when the shell lands.
#
# `dart test` has a snapshot-cache bug in the container this repo was developed in
# (it cannot rename its incremental snapshot), and the directory name contains
# braces, which breaks path handling in the test runner. Executing the test files
# directly avoids both and exercises exactly the same code.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v dart >/dev/null 2>&1; then
  echo "dart not found on PATH. Install the Dart SDK, or run this in the CI image." >&2
  exit 127
fi

dart pub get --offline >/dev/null 2>&1 || dart pub get >/dev/null

status=0
for f in test/*_test.dart; do
  echo "── $f"
  if ! dart run "$f"; then status=1; fi
done

if [[ $status -eq 0 ]]; then
  echo "✓ mobile: all suites passed"
else
  echo "✗ mobile: failures above" >&2
fi
exit $status
