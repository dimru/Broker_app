// ignore_for_file: avoid_print
// Green means verified, and nothing else — enforced in source, like the web gate.
//
// The web has scripts/check-web-tokens.mjs, which failed once in exactly the way
// this guards against: it matched the hex but not the token name, so any rule could
// use green while the gate printed "green is badge-only". On the phone the same
// property has to hold or the seal stops meaning anything.
//
// The rule: `WolloNetTokens.verifiedGreen` may be referenced from exactly one file —
// lib/ui/badge.dart — and the tibeb yarns may be referenced only from decorative
// chrome (the band, the tokens file itself). Anywhere else is a contradiction.

import 'dart:io';

// The badge widget is the ONLY place green may be reached. The yarns may appear
// only in the woven chrome, which paints a pattern and nothing else.
const _greenAllowedIn = {'lib/ui/verification_badge.dart'};
const _yarnAllowedIn = {'lib/ui/chrome.dart'};

void main() {
  var failures = 0;

  void check(String label, Set<String> allowed) {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final rel = file.path.replaceAll('\\', '/');
      // The generated tokens file declares the constants; that is not a use.
      if (rel.endsWith('core/theme/tokens.dart')) continue;
      final source = file.readAsStringSync();
      for (final symbol in allowed.isEmpty ? <String>{} : _symbols(label)) {
        if (source.contains(symbol) && !allowed.contains(rel)) {
          offenders.add('$rel uses $symbol');
        }
      }
    }
    if (offenders.isEmpty) {
      print('✓ $label: referenced only where it is allowed');
    } else {
      failures++;
      for (final o in offenders) {
        print('✗ $label: $o');
      }
      print('  allowed: ${allowed.join(', ')}');
    }
  }

  check('verified green', _greenAllowedIn);
  check('tibeb yarns', _yarnAllowedIn);

  if (failures > 0) {
    exitCode = 1;
  } else {
    print('✓ green is the seal and the decoration is decoration — on the phone too');
  }
}

Set<String> _symbols(String label) => label == 'verified green'
    ? {'WolloNetTokens.verifiedGreen'}
    : {'WolloNetTokens.tibebRed', 'WolloNetTokens.tibebIndigo', 'WolloNetTokens.tibebCream'};
