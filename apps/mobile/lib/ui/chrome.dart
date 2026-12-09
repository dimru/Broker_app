// Shared chrome: the tibeb band, empty states, notices, and the offline banner.
//
// These exist so the phone's chrome is the same cloth as the site's rather than a
// look-alike. The tibeb yarns are decoration-only (the same closed set the web's
// token gate enforces), so nothing here may use them to carry meaning.

import "package:flutter/material.dart";

import "../core/theme/tokens.dart";
import "theme.dart";

/// The woven band. Decoration only — `aria-hidden` equivalent is
/// [ExcludeSemantics] — and the three yarns appear here and nowhere else.
class TibebBand extends StatelessWidget {
  const TibebBand({super.key, this.height = 10, this.opacity = 0.5});
  final double height;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Opacity(
        opacity: opacity,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _TibebPainter()),
        ),
      ),
    );
  }
}

class _TibebPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = WolloNetTokens.tibebIndigo);
    final red = Paint()..color = WolloNetTokens.tibebRed;
    final cream = Paint()..color = WolloNetTokens.tibebCream;
    const step = 18.0;
    for (var x = 0.0; x < size.width; x += step) {
      // A diamond repeated, the way a tibeb border reads at a glance.
      final path = Path()
        ..moveTo(x, size.height / 2)
        ..lineTo(x + step / 2, 1)
        ..lineTo(x + step, size.height / 2)
        ..lineTo(x + step / 2, size.height - 1)
        ..close();
      canvas.drawPath(path, red);
      canvas.drawCircle(Offset(x + step / 2, size.height / 2), 1.4, cream);
    }
  }

  @override
  bool shouldRepaint(CustomPainter old) => false;
}

/// An empty state with a human exit (doc 03 R5) — never "contact support".
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: WolloNetTokens.space4,
        vertical: WolloNetTokens.space6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style:
                bodyStyle(size: WolloNetTokens.h2Size, weight: FontWeight.w600),
          ),
          const SizedBox(height: WolloNetTokens.space2),
          Text(
            body,
            textAlign: TextAlign.center,
            style: bodyStyle(
              size: WolloNetTokens.bodySmallSize,
              color: WolloNetTokens.ink600,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: WolloNetTokens.space4),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
          if (secondaryLabel != null) ...[
            const SizedBox(height: WolloNetTokens.space2),
            TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
          ],
        ],
      ),
    );
  }
}

/// A notice with a sentence a person can act on. `kind` changes the accent, never
/// the copy: warnings and errors both say what happened and what to do.
class Notice extends StatelessWidget {
  const Notice({super.key, required this.child, this.kind = NoticeKind.info});
  final Widget child;
  final NoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      NoticeKind.info => (WolloNetTokens.surface50, WolloNetTokens.ink600),
      NoticeKind.warning => (
          WolloNetTokens.surface50,
          WolloNetTokens.warningText
        ),
      NoticeKind.error => (WolloNetTokens.surface50, WolloNetTokens.dangerRed),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(WolloNetTokens.space3),
      decoration: BoxDecoration(
        color: bg,
        border: Border(left: BorderSide(color: fg, width: 3)),
      ),
      child: DefaultTextStyle.merge(
        style: bodyStyle(size: WolloNetTokens.bodySmallSize, color: fg),
        child: child,
      ),
    );
  }
}

enum NoticeKind { info, warning, error }

/// OfflineBanner — shown when the last read failed for network reasons. It says
/// what is true ("you are offline; what you see was read earlier") rather than
/// claiming a sync that has not happened.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WolloNetTokens.ink900,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: WolloNetTokens.space4,
            vertical: WolloNetTokens.space2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  message,
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.surface0,
                  ),
                ),
              ),
              if (onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  child: Text(
                    "እንደገና",
                    style: bodyStyle(
                      size: WolloNetTokens.bodySmallSize,
                      color: WolloNetTokens.accentAmber,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
