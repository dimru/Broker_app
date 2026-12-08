// Money, formatted the way a buyer in Dessie reads it.
//
// The web has this in badge-core.mjs (formatEtb). The phone screens are where most
// buyers will actually see a price, so it cannot be the surface that gets the
// format wrong.
//
// Two rules that are easy to get wrong and expensive to get wrong:
//   · Amharic uses the ብር suffix; English uses the ETB prefix. Both group
//     thousands with a comma, because that is what Ethiopian prices look like.
//   · The all-in figure is never rounded up or down. 48,800 is 48,800.

/// Formats an amount of Ethiopian birr.
///   am → "12,000 ብር"   en → "ETB 12,000"
String formatEtb(num amount, {String locale = 'am'}) {
  final whole = _group(amount.abs().round().toString());
  final sign = amount < 0 ? '-' : '';
  return locale == 'en' ? 'ETB $sign$whole' : '$sign$whole ብር';
}

/// Formats an all-in upfront figure for a listing card. The tier matters: only
/// Tier A listings carry the mandated "± All-in" line (doc 03), so a Tier B card
/// that shows it would imply a guarantee that was never made.
String formatAllIn({
  required num amount,
  required String tier,
  String locale = 'am',
}) {
  // Refusing loudly is the point: silently rendering the line on a Tier B card
  // would imply a guarantee nobody made, and nobody would see it in a screenshot.
  if (tier != 'A') {
    throw ArgumentError.value(
      tier,
      'tier',
      'the all-in line is Tier A only (doc 03); Tier B has no all-in promise',
    );
  }
  final money = formatEtb(amount, locale: locale);
  // Amharic keeps the figure first and the qualifier after it, the way the price
  // is read aloud; English puts the qualifier first.
  return locale == 'en' ? '± All-in: $money upfront' : '± ጠቅላላ $money ቅድሚያ';
}

/// Thousands separators, no locale package (intl would be a dependency for one
/// function, and this must not drift between platforms).
String _group(String digits) {
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}
