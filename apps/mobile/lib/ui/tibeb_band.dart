// The woven header band — the same cloth as the site's, not a look-alike.
//
// The three tibeb yarns are decoration-only on the web (check-web-tokens.mjs
// enforces that they never carry state), and the same holds here: this widget
// paints a pattern and nothing else. It never sits behind text that matters, and
// it never encodes a badge.
//
// Drawn rather than shipped as an asset so there is no image to go stale against
// the tokens file.

import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';

class TibebBand extends StatelessWidget {
  const TibebBand({super.key, this.height = 14});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: const CustomPaint(painter: _TibebPainter()),
    );
  }
}

class _TibebPainter extends CustomPainter {
  const _TibebPainter();


  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = size.width;

    // Ground: the deepest yarn, so the band reads as the edge of the cloth.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = WolloNetTokens.tibebIndigo,
    );

    // Cream rail.
    final rail = Paint()..color = WolloNetTokens.tibebCream.withValues(alpha: 0.85);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.30, w, h * 0.10), rail);

    // Red diamonds, the tibeb motif, evenly spaced and clipped to the band.
    final diamond = Paint()..color = WolloNetTokens.tibebRed;
    const step = 18.0;
    final cy = h * 0.62;
    final r = h * 0.20;
    for (double cx = step / 2; cx < w; cx += step) {
      final path = Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r, cy)
        ..close();
      canvas.drawPath(path, diamond);
    }
  }

  @override
  bool shouldRepaint(_TibebPainter old) => false;
}
