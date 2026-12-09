// The seal — the one thing this product has that others do not.
//
// The widget takes a BadgeState and NOTHING ELSE, so there is no code path where a
// caller passes a colour or a boolean and gets green. The colour for `verified` is
// WolloNetTokens.verifiedGreen, and that constant appears in this file and nowhere
// else in the app — the same rule the web enforces with check-web-tokens.mjs, kept
// on the phone so a green seal means the same thing on both.
//
// The unverified state names itself. It does not say "pending" or "coming soon":
// for a Tier B listing, unverified IS the honest label, and the copy treats it as
// information rather than an apology.

import 'package:flutter/widgets.dart';

import '../core/badge/badge_rule.dart';
import '../core/theme/tokens.dart';

class Seal extends StatelessWidget {
  const Seal({super.key, required this.state, this.brightness = SealBrightness.onSurface});

  final BadgeState state;
  final SealBrightness brightness;

  @override
  Widget build(BuildContext context) {
    final s = _appearance(state, brightness);
    return Semantics(
      label: s.semanticLabel,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: WolloNetTokens.radiusChip * 2),
        decoration: BoxDecoration(
          color: s.fill,
          borderRadius: BorderRadius.circular(WolloNetTokens.radiusChip),
          border: s.borderColor == null
              ? null
              : Border.all(color: s.borderColor!, width: 1),
        ),
        constraints: const BoxConstraints(minHeight: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: _glyph(s.glyph, s.ink)),
            const SizedBox(width: 4),
            Text(
              s.label,
              style: TextStyle(
                color: s.ink,
                fontSize: WolloNetTokens.badgeSize,
                fontWeight: FontWeight.w700,
                letterSpacing: WolloNetTokens.badgeTracking,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glyph(SealGlyph glyph, Color ink) => CustomPaint(
        size: const Size(10, 10),
        painter: _GlyphPainter(glyph, ink),
      );
}

enum SealBrightness { onSurface, onInk }

enum SealGlyph { check, dash, cross, clock }

class _BadgeAppearance {
  const _BadgeAppearance({
    required this.fill,
    required this.ink,
    required this.label,
    required this.semanticLabel,
    required this.glyph,
    this.borderColor,
  });

  final Color fill;
  final Color ink;
  final String label;
  final String semanticLabel;
  final SealGlyph glyph;
  final Color? borderColor;
}

/// The one place a badge colour is chosen.
///
/// Note what is NOT here: no caller-supplied colour, no `verified: bool`. If a new
/// badge state ever needs a colour, it has to be added here, where `verifiedGreen`
/// is reachable from exactly one branch.
_BadgeAppearance _appearance(BadgeState state, SealBrightness brightness) {
  final onInk = brightness == SealBrightness.onInk;
  switch (state) {
    case BadgeState.verified:
      return const _BadgeAppearance(
        // The single reachable use of the reserved green in the app.
        fill: WolloNetTokens.verifiedGreen,
        ink: WolloNetTokens.surface0,
        label: 'የተረጋገጠ',
        semanticLabel: 'verified — checked by a Wollonet verifier',
        glyph: SealGlyph.check,
      );
    case BadgeState.unverified:
      return _BadgeAppearance(
        fill: onInk ? const Color(0x1AFFFFFF) : WolloNetTokens.surface50,
        ink: onInk ? WolloNetTokens.surface0 : WolloNetTokens.ink600,
        label: 'ያልተረጋገጠ',
        semanticLabel: 'unverified — nobody has checked this listing',
        glyph: SealGlyph.dash,
        borderColor: onInk ? null : WolloNetTokens.border200,
      );
    case BadgeState.failed:
      return _BadgeAppearance(
        fill: onInk ? const Color(0x33B42318) : const Color(0xFFFDECEA),
        ink: WolloNetTokens.dangerRed,
        label: 'አልተረጋገጠም',
        semanticLabel: 'verification failed',
        glyph: SealGlyph.cross,
        borderColor: onInk ? null : const Color(0x33B42318),
      );
    case BadgeState.expired:
      return _BadgeAppearance(
        fill: onInk ? const Color(0x33E8A33D) : const Color(0xFFFDF3E3),
        ink: WolloNetTokens.warningText,
        label: 'ጊዜው አልፎበታል',
        semanticLabel: 'verification expired — it was checked, but no longer current',
        glyph: SealGlyph.clock,
        borderColor: onInk ? null : const Color(0x33B54708),
      );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.ink);
  final SealGlyph glyph;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width, h = size.height;
    switch (glyph) {
      case SealGlyph.check:
        final path = Path()
          ..moveTo(w * 0.12, h * 0.55)
          ..lineTo(w * 0.42, h * 0.83)
          ..lineTo(w * 0.9, h * 0.2);
        canvas.drawPath(path, paint);
      case SealGlyph.dash:
        canvas.drawLine(Offset(w * 0.15, h * 0.5), Offset(w * 0.85, h * 0.5), paint);
      case SealGlyph.cross:
        canvas.drawLine(Offset(w * 0.2, h * 0.2), Offset(w * 0.8, h * 0.8), paint);
        canvas.drawLine(Offset(w * 0.8, h * 0.2), Offset(w * 0.2, h * 0.8), paint);
      case SealGlyph.clock:
        canvas.drawCircle(Offset(w * 0.5, h * 0.5), w * 0.4, paint);
        canvas.drawLine(Offset(w * 0.5, h * 0.28), Offset(w * 0.5, h * 0.5), paint);
        canvas.drawLine(Offset(w * 0.5, h * 0.5), Offset(w * 0.68, h * 0.62), paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.ink != ink;
}
