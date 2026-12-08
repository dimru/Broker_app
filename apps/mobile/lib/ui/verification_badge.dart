// VerificationBadge — the product's most protected component, on the phone.
//
// Same contract as apps/web/src/components/VerificationBadge.tsx:
//
//   · The widget takes a reconciled [Evidence?], NOT a boolean. There is no
//     `verified` flag, so no caller can paint a green seal without a stored,
//     attributed, dated verification whose reference matches the listing's.
//   · Non-colour redundancy (doc 03 §2): verified is FILLED with a 3px rule and
//     a ✓; unverified is OUTLINED with a ⚪. Both survive a grayscale screenshot,
//     which is the review gate — colour never carries the meaning alone.
//   · The label names the verifier and the date, because a seal that only says
//     "verified" is an assertion; one that says WHO and WHEN is evidence.

import "package:flutter/material.dart";

import "../core/badge/badge_rule.dart";
import "../core/theme/tokens.dart";
import "theme.dart";

class VerificationBadge extends StatelessWidget {
  const VerificationBadge({
    super.key,
    required this.badge,
    this.issue = BadgeIssue.noEvidence,
    this.onTap,
  });

  final Evidence? badge;

  /// Why the badge is absent, so the label can be specific instead of vague.
  final BadgeIssue issue;

  /// Opens the evidence sheet. Null when there is nothing to open.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Verified: filled, green, ✓, name + date.
    if (badge != null && issue == BadgeIssue.none) {
      final name = badge!.assignedToName ?? "";
      final date = badge!.performedAt;
      return _Seal(
        filled: true,
        background: WolloNetTokens.verifiedGreen,
        foreground: WolloNetTokens.surface0,
        glyph: _Glyph.check,
        onTap: onTap,
        semanticLabel:
            "የተረጋገጠ። ${name.isEmpty ? "ባለሙያ" : name}${date == null ? "" : "፣ ${formatDate(date)}"}።",
        children: [
          Text("የተረጋገጠ",
              style: latinStyle(
                      size: WolloNetTokens.badgeSize,
                      weight: FontWeight.w700,
                      color: WolloNetTokens.surface0)
                  .copyWith(letterSpacing: 0.4)),
          // The label and the verifier's name need air between them: without this
          // they render as "የተረጋገጠHanna Tesfaye". The screenshot harness caught
          // it; no unit test did.
          if (name.isNotEmpty || date != null) const SizedBox(width: 6),
          if (name.isNotEmpty || date != null)
            Flexible(
              child: Text(
                [
                  if (name.isNotEmpty) name,
                  if (date != null) formatDate(date),
                ].join(" · "),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: latinStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: WolloNetTokens.surface0)
                    .copyWith(
                  color: WolloNetTokens.surface0.withValues(alpha: 0.92),
                ),
              ),
            ),
        ],
      );
    }

    // Expired is its own state (doc 03 §2) — amber, triangle, and it says so.
    if (issue == BadgeIssue.expired) {
      return _Seal(
        filled: false,
        background: WolloNetTokens.surface0,
        foreground: WolloNetTokens.warningText,
        border: WolloNetTokens.accentAmber,
        glyph: _Glyph.warning,
        onTap: onTap,
        semanticLabel: "ማረጋገጫው አልፎበታል።",
        children: [
          Text("ማረጋገጫው አልፎበታል",
              style: latinStyle(
                  size: WolloNetTokens.badgeSize,
                  weight: FontWeight.w700,
                  color: WolloNetTokens.warningText)),
        ],
      );
    }

    final label = issue == BadgeIssue.mismatch ? "ማስረጃ አልተገኘም" : "ያልተረጋገጠ";
    return _Seal(
      filled: false,
      background: WolloNetTokens.surface0,
      foreground: WolloNetTokens.unverifiedGrey,
      border: WolloNetTokens.border200,
      glyph: _Glyph.circle,
      onTap: onTap,
      semanticLabel: "$label።",
      children: [
        Text(label,
            style: latinStyle(
                size: WolloNetTokens.badgeSize,
                weight: FontWeight.w600,
                color: WolloNetTokens.unverifiedGrey)),
      ],
    );
  }
}

enum _Glyph { check, circle, warning }

/// The chip itself. Geometry is shared by all three states so a difference in
/// trust reads as a difference in information, never in design quality.
class _Seal extends StatelessWidget {
  const _Seal({
    required this.filled,
    required this.background,
    required this.foreground,
    required this.glyph,
    required this.children,
    required this.semanticLabel,
    this.border,
    this.onTap,
  });

  final bool filled;
  final Color background;
  final Color foreground;
  final Color? border;
  final _Glyph glyph;
  final List<Widget> children;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Semantics(
      label: semanticLabel,
      container: true,
      excludeSemantics: false,
      child: Container(
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(WolloNetTokens.radiusChip),
          border: border == null ? null : Border.all(color: border!),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The 3px left rule that survives grayscale, drawn as a bar rather
            // than a border so it cannot be lost to a rounded corner.
            Container(
              width: 3,
              height: 16,
              margin: const EdgeInsets.only(right: 7),
              color: filled
                  ? foreground.withValues(alpha: 0.9)
                  : Colors.transparent,
            ),
            SizedBox(
                width: 12,
                height: 12,
                child: CustomPaint(painter: _GlyphPainter(glyph, foreground))),
            const SizedBox(width: 6),
            ...children,
          ],
        ),
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(WolloNetTokens.radiusChip),
      child: content,
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case _Glyph.check:
        final path = Path()
          ..moveTo(size.width * 0.18, size.height * 0.53)
          ..lineTo(size.width * 0.42, size.height * 0.77)
          ..lineTo(size.width * 0.85, size.height * 0.27);
        canvas.drawPath(path, p..strokeWidth = 2);
      case _Glyph.circle:
        canvas.drawCircle(
            size.center(Offset.zero), size.width * 0.37, p..strokeWidth = 1.5);
      case _Glyph.warning:
        final path = Path()
          ..moveTo(size.width * 0.5, size.height * 0.13)
          ..lineTo(size.width * 0.88, size.height * 0.84)
          ..lineTo(size.width * 0.12, size.height * 0.84)
          ..close();
        canvas.drawPath(path, p..strokeWidth = 1.5);
        canvas.drawLine(
          Offset(size.width * 0.5, size.height * 0.42),
          Offset(size.width * 0.5, size.height * 0.6),
          p,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

/// "3 ታህሳስ 2026" — Ethiopian users read day-month-year. No intl package; the
/// month names are a closed set and a dependency for one format would drift.
String formatDate(DateTime utc) {
  final local = utc.toLocal();
  const months = [
    "",
    "ጃንዩወሪ",
    "ፌብሩወሪ",
    "ማርች",
    "ኤፕሪል",
    "ሜይ",
    "ጁን",
    "ጁላይ",
    "ኦገስት",
    "ሴፕቴምበር",
    "ኦክቶበር",
    "ኖቬምበር",
    "ዲሴምበር",
  ];
  return "${local.day} ${months[local.month]} ${local.year}";
}
