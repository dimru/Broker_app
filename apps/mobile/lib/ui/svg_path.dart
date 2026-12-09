// A tiny SVG path parser, for the line glyphs drawn in the UI.
//
// It was private to home_screen.dart, which made the one bug it ever had
// impossible to test: the parser threw inside paint(), the widget the glyph
// decorates vanished, and no unit test could reach the parser to notice. It is
// public and separately tested now for exactly that reason.
//
// WHY THIS IS NOT A REGEX TOKENIZER
//
// The first version split the string with a "number" regex. That is wrong for
// arcs, because SVG packs the two flags into single characters that sit flush
// against the next coordinate:
//
//     a5 5 0 0110 0      rx=5 ry=5 rot=0  large=0 sweep=1 dx=10 dy=0
//                          └──┘ └─────── two flags and a 10, NOT the number 110
//
// The regex read "0110" as one number, so every arc after it pointed somewhere
// else, and the goods glyph's bag handle was drawn as a stub. Nothing threw
// (a tryParse fallback hid it), so the only way to catch it was to assert the
// resulting geometry — which test/glyph_parser_test.dart now does.
//
// Rules:
//   · a letter switches command; numbers belong to the current command;
//   · arc flags are single characters, 0 or 1;
//   · running out of arguments draws what it can and stops — a glyph is
//     decoration and must never be able to crash the screen it decorates.

import "dart:ui";

/// Parses the M/L/H/V/a/z subset the glyphs use into a [Path].
Path parseGlyphPath(String d) {
  final p = _Cursor(d);
  final path = Path();
  var x = 0.0, y = 0.0;
  var cmd = "M";

  while (p.hasMore) {
    if (p.peekIsCommandLetter) {
      cmd = p.readLetter();
      if (cmd == "z" || cmd == "Z") {
        path.close();
        continue;
      }
    } else if (cmd == "z" || cmd == "Z") {
      // Numbers after a close have no command; skip them rather than loop.
      p.readNumber();
      continue;
    }

    switch (cmd) {
      case "M":
      case "m":
        final nx = p.readNumber(), ny = p.readNumber();
        if (cmd == "m") {
          x += nx;
          y += ny;
        } else {
          x = nx;
          y = ny;
        }
        path.moveTo(x, y);
        // Subsequent pairs in the same M are implicit line-tos.
        cmd = cmd == "M" ? "L" : "l";
      case "L":
      case "l":
        final nx = p.readNumber(), ny = p.readNumber();
        if (cmd == "l") {
          x += nx;
          y += ny;
        } else {
          x = nx;
          y = ny;
        }
        path.lineTo(x, y);
      case "H":
        x = p.readNumber();
        path.lineTo(x, y);
      case "h":
        x += p.readNumber();
        path.lineTo(x, y);
      case "V":
        y = p.readNumber();
        path.lineTo(x, y);
      case "v":
        y += p.readNumber();
        path.lineTo(x, y);
      case "a":
      case "A":
        final rx = p.readNumber(), ry = p.readNumber();
        p.readNumber(); // x-axis rotation
        p.readFlag(); // large-arc flag: ONE character
        p.readFlag(); // sweep flag: ONE character
        final dx = p.readNumber(), dy = p.readNumber();
        final relative = cmd == "a";
        final ex = relative ? x + dx : dx;
        final ey = relative ? y + dy : dy;
        path.arcToPoint(
          Offset(ex, ey),
          radius: Radius.elliptical(rx, ry),
        );
        x = ex;
        y = ey;
      default:
        // Unknown command: consume one token so the loop always advances.
        p.readNumber();
    }
  }
  return path;
}

class _Cursor {
  _Cursor(this.s);
  final String s;
  int i = 0;

  bool get hasMore => _skipSpace() < s.length;

  int _skipSpace() {
    while (i < s.length && (s[i] == " " || s[i] == "," || s[i] == "\n" || s[i] == "\t")) {
      i++;
    }
    return i;
  }

  static final _letter = RegExp(r"[A-Za-z]");

  bool get peekIsCommandLetter {
    final j = _skipSpace();
    return j < s.length && _letter.hasMatch(s[j]);
  }

  String readLetter() {
    _skipSpace();
    return s[i++];
  }

  /// A signed decimal. Returns 0 at end of input rather than throwing.
  double readNumber() {
    final j = _skipSpace();
    if (j >= s.length) return 0;
    final start = i;
    if (s[i] == "-" || s[i] == "+") i++;
    var sawDigit = false;
    while (i < s.length && _isDigit(s[i])) {
      i++;
      sawDigit = true;
    }
    if (i < s.length && s[i] == ".") {
      i++;
      while (i < s.length && _isDigit(s[i])) {
        i++;
        sawDigit = true;
      }
    }
    if (!sawDigit) {
      // Not a number at all (e.g. a command letter where a value was expected).
      // Do not consume it — the main loop will pick it up as a command.
      i = start;
      return 0;
    }
    return double.tryParse(s.substring(start, i)) ?? 0;
  }

  /// An arc flag is exactly one character, 0 or 1, and is NOT part of the
  /// following number. This is the whole reason for a hand-written cursor.
  bool readFlag() {
    _skipSpace();
    if (i < s.length && (s[i] == "0" || s[i] == "1")) {
      final v = s[i] == "1";
      i++;
      return v;
    }
    return false;
  }

  static bool _isDigit(String c) => c.codeUnitAt(0) >= 0x30 && c.codeUnitAt(0) <= 0x39;
}
