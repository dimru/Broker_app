// GENERATED from packages/tokens/tokens.json — do not hand-edit.
// Regenerate: node scripts/generate-tokens.mjs
import 'package:flutter/widgets.dart';

@immutable
class WolloNetTokens {
  const WolloNetTokens._();

  // Reserved: verified green is the badge and nothing else.
  static const Color verifiedGreen = Color(0xFF0E7C57);
  static const Color unverifiedGrey = Color(0xFF6B7280);
  static const Color brandPrimary = Color(0xFF0B4F6C);
  static const Color brandPrimaryDark = Color(0xFF083A4F);
  static const Color accentAmber = Color(0xFFE8A33D);
  static const Color warningText = Color(0xFFB54708);
  static const Color dangerRed = Color(0xFFB42318);
  static const Color ink900 = Color(0xFF101418);
  static const Color ink600 = Color(0xFF4B5563);
  static const Color ink400 = Color(0xFF9CA3AF);
  static const Color surface0 = Color(0xFFFFFFFF);
  static const Color surface50 = Color(0xFFF5F7F6);
  static const Color border200 = Color(0xFFE5E7EB);

  // The tibeb yarns. Same closed, decoration-only set as the web: they may appear
  // on the woven chrome and nowhere else. Kept in parity here so the phone's header
  // band is the same cloth as the site's, not a look-alike.
  static const Color tibebRed = Color(0xFF8C3B2A);
  static const Color tibebIndigo = Color(0xFF24406B);
  static const Color tibebCream = Color(0xFFF3EADB);

  static const List<double> space = <double>[0, 4, 8, 12, 16, 24, 32, 48];

  // The same scale as named constants. Indexing a list is not a constant
  // expression in Dart, so `const EdgeInsets.all(WolloNetTokens.space[4])` does
  // not compile — and dropping const from every widget to work around that costs
  // the whole tree its const-ness. Generated, like everything else in this file.
  static const double space0 = 0;
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 24;
  static const double space6 = 32;
  static const double space7 = 48;
  static const double radiusChip = 4;
  static const double radiusCard = 8;
  static const double radiusSheet = 16;
  static const double radiusPill = 999;

  static const double bodySize = 16;
  static const double bodySmallSize = 14;
  static const double priceSize = 20;
  static const double badgeSize = 12;
  static const double h1Size = 24;
  static const double h2Size = 20;
  static const double displaySize = 28;

  static const double bodyLineHeight = 1.55;
  static const double badgeTracking = 0.04; // em

  // Ethiopic script needs more size and leading than Latin at the same nominal size.
  static const double ethiopicSizeDelta = 1;
  static const double ethiopicLineHeightDelta = 0.08;

  static const double touchMinTarget = 48;
  static const double touchMinGap = 8;

  static const Duration microMs = Duration(milliseconds: 150);
  static const Duration transitionMs = Duration(milliseconds: 250);
  static const Duration sheetMs = Duration(milliseconds: 400);
  static const Cubic easing = Cubic(0.2, 0, 0, 1);
}
