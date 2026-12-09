// Typography and surfaces, built on the generated tokens.
//
// Amharic needs more size and leading than Latin at the same nominal size, and the
// token file carries that delta rather than leaving each screen to remember it.
// The font here is the platform default: bundling Noto Sans Ethiopic (as the web
// bundles its Amharic faces) is a real dependency and its own change. Until then
// the phone uses whatever the device has, which on Android renders Ethiopic
// correctly — and this comment says so rather than implying parity we do not have.

import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';

ThemeData wollonetTheme() {
  const base = ColorScheme.light(
    primary: WolloNetTokens.brandPrimary,
    onPrimary: WolloNetTokens.surface0,
    secondary: WolloNetTokens.accentAmber,
    onSecondary: WolloNetTokens.ink900,
    surface: WolloNetTokens.surface0,
    onSurface: WolloNetTokens.ink900,
    error: WolloNetTokens.dangerRed,
    onError: WolloNetTokens.surface0,
  );

  TextStyle body({double? size, Color? color, FontWeight? weight}) => TextStyle(
        fontSize: (size ?? WolloNetTokens.bodySize) + WolloNetTokens.ethiopicSizeDelta,
        height: WolloNetTokens.bodyLineHeight + WolloNetTokens.ethiopicLineHeightDelta,
        color: color ?? WolloNetTokens.ink900,
        fontWeight: weight,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: WolloNetTokens.surface50,
    splashFactory: InkSparkle.splashFactory,
    textTheme: TextTheme(
      displaySmall: body(size: WolloNetTokens.displaySize, weight: FontWeight.w700),
      headlineSmall: body(size: WolloNetTokens.h2Size, weight: FontWeight.w700),
      titleMedium: body(size: WolloNetTokens.bodySize, weight: FontWeight.w600),
      bodyMedium: body(),
      bodySmall: body(size: WolloNetTokens.bodySmallSize, color: WolloNetTokens.ink600),
      labelLarge: body(size: WolloNetTokens.bodySmallSize, weight: FontWeight.w600),
    ),
    dividerTheme: const DividerThemeData(
      color: WolloNetTokens.border200,
      thickness: 1,
      space: 1,
    ),
  );
}
