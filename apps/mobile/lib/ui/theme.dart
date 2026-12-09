// The app's ThemeData, built from the generated token file and nothing else.
//
// The web builds its look from CSS custom properties written by
// scripts/generate-tokens.mjs; the phone builds it from tokens.dart written by the
// same script. Neither is allowed to invent a colour, so a hue that appears on the
// phone appears on the site and a review does not have to compare hexes by eye.
//
// Two constraints carried over from the design rules:
//   · verified green is RESERVED. It appears in the badge and the seal's 3px rule
//     and nowhere else. There is deliberately no `primary: verifiedGreen` here —
//     a green button would dilute the one signal the product sells.
//   · Ethiopic text needs more leading than Latin at the same nominal size, so
//     the body styles carry the delta from tokens rather than the raw size.

import "package:flutter/material.dart";

import "../core/theme/tokens.dart";

/// The single ThemeData. No per-screen overrides; if a screen needs a new colour
/// it needs a token, and tokens are generated.
/// The family every style below names.
///
/// It DEFAULTS to the bundled NotoSansEthiopic (see pubspec: assets/fonts), not
/// to the platform's font. Relying on the device was wrong: Android does not
/// guarantee an Ethiopic face, and the first native run of this app drew every
/// Amharic string as a box. The screenshot harness can still override the family
/// when it wants to pin a different face.
const String kWolloNetFontFamily = "NotoSansEthiopic";

ThemeData wolloNetTheme({String? fontFamily, List<String>? fontFallback}) {
  final base = ThemeData.light(useMaterial3: true);

  // Amharic is the default script on every surface, so the text theme is built
  // for Ethiopic: body size plus the delta, and taller leading. Latin strings set
  // `lang: "en"` and get the untranslated size where it matters (prices, refs).
  // ignore: prefer_const_constructors — built from runtime deltas
  final family = fontFamily ?? kWolloNetFontFamily;
  final body = TextStyle(
    fontFamily: family,
    fontFamilyFallback: fontFallback,
    fontSize: WolloNetTokens.bodySize + WolloNetTokens.ethiopicSizeDelta,
    height:
        WolloNetTokens.bodyLineHeight + WolloNetTokens.ethiopicLineHeightDelta,
    color: WolloNetTokens.ink900,
  );

  return base.copyWith(
    scaffoldBackgroundColor: WolloNetTokens.surface0,
    colorScheme: base.colorScheme.copyWith(
      primary: WolloNetTokens.brandPrimary,
      onPrimary: WolloNetTokens.surface0,
      secondary: WolloNetTokens.accentAmber,
      error: WolloNetTokens.dangerRed,
      surface: WolloNetTokens.surface0,
      onSurface: WolloNetTokens.ink900,
    ),
    textTheme: base.textTheme.copyWith(
      displaySmall: body.copyWith(
        fontSize: WolloNetTokens.displaySize,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      headlineSmall: body.copyWith(
        fontSize: WolloNetTokens.h1Size,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      titleLarge: body.copyWith(
        fontSize: WolloNetTokens.h2Size,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      titleMedium: body.copyWith(
        fontSize: WolloNetTokens.bodySize,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: body,
      bodyMedium: body,
      // labelLarge is what Material's buttons and chips resolve their text from.
      // Leaving it at the base value meant every ChoiceChip and every button in
      // the app lost the Ethiopic family — visible as tofu on the browse chips and
      // the sell form's vertical picker, while the surrounding Text was correct.
      labelLarge: body.copyWith(
        fontSize: WolloNetTokens.bodySmallSize,
        fontWeight: FontWeight.w600,
      ),
      bodySmall: body.copyWith(
        fontSize: WolloNetTokens.bodySmallSize,
        color: WolloNetTokens.ink600,
      ),
      labelSmall: body.copyWith(
        fontSize: WolloNetTokens.badgeSize,
        letterSpacing: WolloNetTokens.badgeSize * WolloNetTokens.badgeTracking,
        fontWeight: FontWeight.w600,
      ),
    ),
    // The navigation bar does NOT inherit textTheme.labelSmall: Material gives
    // NavigationDestination labels their own style (labelMedium), which my text
    // theme never overrode — so on a device whose system font lacks Ethiopic the
    // Amharic tab labels render as boxes while every other screen is fine. The
    // theme must carry the family through, not each widget.
    // Chips resolve labelStyle from ChipTheme before falling back to textTheme,
    // so a theme that skips this still ships tofu chips on a device without an
    // Ethiopic system font.
    chipTheme: base.chipTheme.copyWith(
      labelStyle: body.copyWith(
        fontSize: WolloNetTokens.bodySmallSize,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: WolloNetTokens.surface0,
      side: const BorderSide(color: WolloNetTokens.border200),
    ),
    navigationBarTheme: NavigationBarThemeData(
      labelTextStyle: WidgetStateProperty.all(
        body.copyWith(
          fontSize: WolloNetTokens.badgeSize + 2,
          fontWeight: FontWeight.w600,
          color: WolloNetTokens.ink900,
        ),
      ),
    ),
    // 48dp minimum target is a token, not a convention (doc 03 §13).
    materialTapTargetSize: MaterialTapTargetSize.padded,
    dividerTheme: const DividerThemeData(
      color: WolloNetTokens.border200,
      thickness: 1,
      space: 1,
    ),
  );
}

/// Ethiopic-aware text style helper. Screens use this rather than raw TextStyle
/// so the size/leading delta is applied once.
TextStyle bodyStyle({Color? color, FontWeight? weight, double? size}) =>
    TextStyle(
      fontSize:
          (size ?? WolloNetTokens.bodySize) + WolloNetTokens.ethiopicSizeDelta,
      height: WolloNetTokens.bodyLineHeight +
          WolloNetTokens.ethiopicLineHeightDelta,
      color: color ?? WolloNetTokens.ink900,
      fontWeight: weight,
    );

/// Latin strings inside Amharic copy (reference numbers, "WolloNet field
/// verifier", prices in the all-in line) get the untranslated metrics.
TextStyle latinStyle({Color? color, FontWeight? weight, double? size}) =>
    TextStyle(
      fontSize: size ?? WolloNetTokens.bodySize,
      height: WolloNetTokens.bodyLineHeight,
      color: color ?? WolloNetTokens.ink900,
      fontWeight: weight,
    );
