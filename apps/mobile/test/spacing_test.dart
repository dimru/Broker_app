// ignore_for_file: avoid_print
// The spacing constants must equal the generated token scale.
//
// Sp exists because a List<double> index is not a constant expression. The risk
// that buys is a quiet divergence: tokens.json changes, the generated Dart
// changes, and the UI keeps using the old numbers.
//
// This reads tokens.dart as TEXT rather than importing it. tokens.dart imports
// package:flutter, and dart:ui does not exist outside a Flutter engine — importing
// it here would drag the whole framework into a plain `dart run`, which is exactly
// what the repo's mobile CI cannot do. Text-parsing the generated file is less
// elegant and more truthful about what this environment can check.

import 'dart:io';

import 'package:wollonet_mobile/core/theme/spacing.dart';

void main() {
  final file = File('lib/core/theme/tokens.dart');
  if (!file.existsSync()) {
    stderr.writeln('✗ spacing: lib/core/theme/tokens.dart not found — run from apps/mobile');
    exitCode = 1;
    return;
  }

  final source = file.readAsStringSync();
  final match = RegExp(r'static const List<double> space = <double>\[([^\]]*)\]')
      .firstMatch(source);
  if (match == null) {
    stderr.writeln('✗ spacing: could not find the space scale in tokens.dart');
    exitCode = 1;
    return;
  }

  final tokens = match
      .group(1)!
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .map(double.parse)
      .toList();

  if (tokens.length != Sp.scale.length) {
    stderr.writeln('✗ spacing: tokens has ${tokens.length} stops, Sp has ${Sp.scale.length}');
    exitCode = 1;
    return;
  }
  for (var i = 0; i < tokens.length; i++) {
    if (tokens[i] != Sp.scale[i]) {
      stderr.writeln('✗ spacing: stop $i is ${tokens[i]} in tokens, ${Sp.scale[i]} in Sp');
      exitCode = 1;
      return;
    }
  }

  print('✓ spacing: Sp.scale matches the generated token scale (${Sp.scale.length} stops)');
}
