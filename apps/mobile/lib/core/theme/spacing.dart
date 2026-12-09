// Spacing, in a form const constructors can use.
//
// WolloNetTokens.space is a List<double>, and `list[4]` is not a constant
// expression, so EdgeInsets/SizedBox could never be const with it. Rather than
// sprinkle magic numbers through the UI, these are named constants whose values
// are pinned to the generated list by test/spacing_test.dart.
//
// This file deliberately imports nothing. The pin test reads tokens.dart as TEXT
// and compares numbers, so it runs under plain `dart run` — the repo's mobile CI
// has no Flutter toolchain and tool/check.sh counts on that.

class Sp {
  const Sp._();

  static const double s0 = 0;
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double s7 = 48;

  /// The scale as a list, for the pin test.
  static const List<double> scale = <double>[s0, s1, s2, s3, s4, s5, s6, s7];
}
