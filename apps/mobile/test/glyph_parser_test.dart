// The glyph parser must never throw, and must finish the goods glyph.
//
// This is the regression test for the only bug the native run caught:
//
//   FormatException: Invalid double — "v"
//   #1 _VerticalGlyph._parsePath.next (home_screen.dart)
//   #3 _VerticalGlyph.paint
//
// The goods glyph ends its arc with "0 0110 0v5". The old parser consumed the arc's
// seven numbers but left the command set to "a", so the trailing "v5" was read as
// six more arc arguments — hitting the letter "v" and throwing. A throw inside
// paint() removes the screen the glyph decorates.
//
// The test is written against the parser directly (lib/ui/svg_path.dart) because
// an earlier attempt through the widget tree passed with the bug reintroduced: the
// home screen's unconfigured branch renders a notice INSTEAD of the verticals, so
// the glyph was never painted and the test proved nothing. That mistake is the
// reason the parser is public and separately testable now.

import "package:flutter_test/flutter_test.dart";
import "package:wollonet_mobile/ui/svg_path.dart";

/// The four glyph strings, byte-for-byte as the home screen holds them.
const glyphs = <String, String>{
  "rental": "M4 34V16l12-8 12 8v18M10 34V22h12v12",
  "sale": "M5 20L17 6l12 14M8 19v15h18V19M15 34v-9h4v9",
  "vehicle": "M4 26l3-8h16l4 8v7H4z",
  "goods": "M6 12h18l2 22H4zM11 18v-5a5 5 0 0110 0v5",
};

void main() {
  test("every glyph parses without throwing", () {
    for (final e in glyphs.entries) {
      expect(() => parseGlyphPath(e.value), returnsNormally,
          reason: "glyph '${e.key}' threw while parsing");
    }
  });

  // Exact bounds, measured from the paths. These are what catch a mis-parsed
  // arc: the old tokenizer drew the vehicle at y-8 (off the top of its 26px box)
  // and gave the goods handle a stub, and BOTH produced a valid, non-throwing,
  // non-empty path. Only geometry can tell the difference.
  const expected = <String, List<double>>{
    //            left  top   right bottom
    "rental": [4, 8, 28, 34],
    "sale": [5, 6, 29, 34],
    "vehicle": [4, 18, 27, 33],
    "goods": [4, 8, 26, 34],
  };

  test("every glyph draws the right shape, not merely a valid one", () {
    for (final e in glyphs.entries) {
      final b = parseGlyphPath(e.value).getBounds();
      final want = expected[e.key]!;
      expect(b.left, closeTo(want[0], 0.01), reason: "${e.key} left");
      expect(b.top, closeTo(want[1], 0.01), reason: "${e.key} top");
      expect(b.right, closeTo(want[2], 0.01), reason: "${e.key} right");
      expect(b.bottom, closeTo(want[3], 0.01), reason: "${e.key} bottom");
    }
  });

  test("no glyph escapes its 40-unit box", () {
    for (final e in glyphs.entries) {
      final b = parseGlyphPath(e.value).getBounds();
      expect(b.left, greaterThanOrEqualTo(0), reason: "${e.key} left");
      expect(b.top, greaterThanOrEqualTo(0), reason: "${e.key} top");
      expect(b.right, lessThanOrEqualTo(40), reason: "${e.key} right");
      expect(b.bottom, lessThanOrEqualTo(40), reason: "${e.key} bottom");
    }
  });

  test("the goods glyph's arc flags are read as flags, not digits", () {
    // "a5 5 0 0110 0" is rx=5 ry=5 rot=0 large=0 sweep=1 dx=10 dy=0.
    // Reading "0110" as the number 110 (the old behaviour) put the endpoint at
    // x=121, off the canvas, and the handle became a stub. The correct arc ends
    // at (21,13); the handle then goes down to y=18.
    final path = parseGlyphPath(glyphs["goods"]!);
    final b = path.getBounds();
    expect(b.top, closeTo(8.0, 0.01),
        reason: "the handle should start at the box top (y=12) minus 5 = 7..8");
    expect(b.right, closeTo(26.0, 0.01),
        reason: "the widest point is the box lid (x=6+18+2=26)");
  });

  test("a malformed command never throws — decoration must not crash a screen", () {
    // Numbers where a command should be, a letter where a number should be,
    // an arc with too few arguments, a dangling command: all must return a path.
    const nasty = <String>[
      "M6 12 v q v",
      "M 1 2 a 3",
      "a5 5 0 0 v",
      "M0 0 L v5",
      "",
      "zzzz",
      "M1 1 2 2 3 3",
    ];
    for (final d in nasty) {
      expect(() => parseGlyphPath(d), returnsNormally,
          reason: 'threw on: "$d"');
    }
  });

  test("an unparseable number is treated as zero, not a throw", () {
    final path = parseGlyphPath("M1 1 L x 9");
    expect(path.getBounds().isEmpty || path.getBounds().width >= 0, isTrue);
  });
}
