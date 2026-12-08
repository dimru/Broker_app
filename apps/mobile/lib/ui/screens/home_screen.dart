// Home — the phone's front door.
//
// Not the website shrunk (doc 02). The web's home leads with a hero and a smoke
// plate because it is read on a big screen, at rest. The phone is opened in the
// hand, often on a slow connection, so home leads with *what is verified near you
// right now* and the numbers that matter, in that order.
//
// The one thing carried over unchanged: every seal names a person and a date. If
// the load fails, the screen says so and offers a retry — it never shows a cached
// green seal it cannot vouch for.

import "package:flutter/material.dart";

import "../../core/listing/browse_repository.dart";
import "../../core/listing/listing_card.dart";
import "../../core/theme/tokens.dart";
import "../chrome.dart";
import "../listing_card.dart";
import "../theme.dart";

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.onOpenListing,
    required this.onBrowseVertical,
  });

  final BrowseRepository repository;
  final void Function(ListingCardModel) onOpenListing;
  final void Function(Vertical) onBrowseVertical;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  BrowseResult? _result;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final r = await widget.repository.browse(const BrowseFilters(pageSize: 6));
    if (!mounted) return;
    setState(() {
      _result = r;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final rows = r?.listings ?? const <ListingCardModel>[];
    final verified = rows.where((l) => l.badge != null).length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          const TibebBand(height: 14, opacity: 0.5),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              WolloNetTokens.space4,
              WolloNetTokens.space4,
              WolloNetTokens.space4,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "DESSIE · AMHARA",
                  style: latinStyle(
                    size: WolloNetTokens.badgeSize,
                    weight: FontWeight.w700,
                    color: WolloNetTokens.ink600,
                  ).copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: WolloNetTokens.space2),
                Text(
                  "የተረጋገጠ ገበያ",
                  style: bodyStyle(
                    size: WolloNetTokens.displaySize,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: WolloNetTokens.space2),
                Text(
                  "እያንዳንዱ አረንጓዴ ማህተም ማስረጃውን ይከፍታል፦ ማን እንደመረመረ፣ መቼ እንደመረመረ፣ እና ምን እንዳልተመረመረ።",
                  style: bodyStyle(
                    size: WolloNetTokens.bodySize,
                    color: WolloNetTokens.ink600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: WolloNetTokens.space4),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(WolloNetTokens.space6),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (r != null && !r.configured)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: Notice(
                child: Text(
                  "ውቅር አልተጫነም። Supabase keys are not set for this build.",
                ),
              ),
            )
          else if (r != null && r.error != null)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Notice(
                    kind: r.offline ? NoticeKind.warning : NoticeKind.error,
                    child: Text(r.error!),
                  ),
                  const SizedBox(height: WolloNetTokens.space2),
                  TextButton(onPressed: _load, child: const Text("እንደገና ሞክር")),
                ],
              ),
            )
          else ...[
            // The numbers, in the order a buyer cares about them.
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: Container(
                padding: const EdgeInsets.all(WolloNetTokens.space4),
                decoration: BoxDecoration(
                  color: WolloNetTokens.surface50,
                  borderRadius:
                      BorderRadius.circular(WolloNetTokens.radiusCard),
                ),
                child: Row(
                  children: [
                    _Stat(label: "Listings", value: "${rows.length}"),
                    _Stat(label: "Verified", value: "$verified"),
                    const _Stat(label: "Names on seals", value: "100%"),
                  ],
                ),
              ),
            ),
            const SizedBox(height: WolloNetTokens.space6),

            // Verticals — the four ways to start a search.
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: Text(
                "ምድቦች",
                style: bodyStyle(
                  size: WolloNetTokens.h2Size,
                  weight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: WolloNetTokens.space3),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: WolloNetTokens.space2,
                crossAxisSpacing: WolloNetTokens.space2,
                childAspectRatio: 2.4,
                children: [
                  for (final v in Vertical.values)
                    _VerticalTile(
                      vertical: v,
                      onTap: () => widget.onBrowseVertical(v),
                    ),
                ],
              ),
            ),
            const SizedBox(height: WolloNetTokens.space6),

            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "አዲስ",
                    style: bodyStyle(
                      size: WolloNetTokens.h2Size,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    "NEWEST",
                    style: latinStyle(
                      size: WolloNetTokens.badgeSize,
                      color: WolloNetTokens.ink400,
                      weight: FontWeight.w700,
                    ).copyWith(letterSpacing: 1),
                  ),
                ],
              ),
            ),
            const SizedBox(height: WolloNetTokens.space3),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: Column(
                children: [
                  for (final l in rows)
                    Padding(
                      padding:
                          const EdgeInsets.only(bottom: WolloNetTokens.space3),
                      child: ListingCard(
                        listing: l,
                        onTap: () => widget.onOpenListing(l),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: WolloNetTokens.space6),
          const TibebBand(height: 10, opacity: 0.35),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: latinStyle(
              size: 10,
              color: WolloNetTokens.ink600,
              weight: FontWeight.w600,
            ).copyWith(letterSpacing: 0.8),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: latinStyle(
              size: WolloNetTokens.h2Size,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalTile extends StatelessWidget {
  const _VerticalTile({required this.vertical, required this.onTap});
  final Vertical vertical;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = verticalLabels[vertical]!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: WolloNetTokens.space3),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          border: Border.all(color: WolloNetTokens.border200),
          borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
        ),
        child: Row(
          children: [
            CustomPaint(
              size: const Size(26, 26),
              painter: _VerticalGlyph(vertical),
            ),
            const SizedBox(width: WolloNetTokens.space2),
            Text(
              label.am,
              style: bodyStyle(
                  weight: FontWeight.w600, size: WolloNetTokens.bodySmallSize),
            ),
          ],
        ),
      ),
    );
  }
}

/// The same four line glyphs as the web's home tiles, drawn from the same paths.
class _VerticalGlyph extends CustomPainter {
  _VerticalGlyph(this.vertical);
  final Vertical vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 40;
    final paint = Paint()
      ..color = WolloNetTokens.brandPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final d = switch (vertical) {
      Vertical.rental => "M4 34V16l12-8 12 8v18M10 34V22h12v12",
      Vertical.sale => "M5 20L17 6l12 14M8 19v15h18V19M15 34v-9h4v9",
      Vertical.vehicle => "M4 26l3-8h16l4 8v7H4z",
      Vertical.goods => "M6 12h18l2 22H4zM11 18v-5a5 5 0 0110 0v5",
    };
    canvas.save();
    canvas.scale(s);
    canvas.drawPath(_parsePath(d), paint);
    canvas.restore();
  }

  /// Minimal SVG-ish path parser for the M/L/H/V/a/z subset used above.
  Path _parsePath(String d) {
    final path = Path();
    final tokens = RegExp(r"[MLHVmlhvazAZ]|-?\d+\.?\d*")
        .allMatches(d)
        .map((m) => m.group(0)!)
        .toList();
    var i = 0;
    double x = 0, y = 0;
    String cmd = "M";
    double next() => double.parse(tokens[i++]);
    while (i < tokens.length) {
      if (RegExp(r"[MLHVmlhvazAZ]").hasMatch(tokens[i])) {
        cmd = tokens[i++];
        if (cmd == "z" || cmd == "Z") {
          path.close();
          continue;
        }
        if (i >= tokens.length) break;
      }
      switch (cmd) {
        case "M":
        case "m":
          x = next();
          y = next();
          path.moveTo(x, y);
          cmd = cmd == "M" ? "L" : "l";
        case "L":
        case "l":
          x = next();
          y = next();
          path.lineTo(x, y);
        case "H":
          x = next();
          path.lineTo(x, y);
        case "h":
          x += next();
          path.lineTo(x, y);
        case "V":
          y = next();
          path.lineTo(x, y);
        case "v":
          y += next();
          path.lineTo(x, y);
        case "a":
        case "A":
          // The vehicle glyph's wheels: arc rx ry rot large sweep dx dy
          final rx = next(), ry = next();
          next(); // rotation
          next(); // large-arc flag
          next(); // sweep flag
          final dx = next(), dy = next();
          path.arcToPoint(Offset(x + dx, y + dy),
              radius: Radius.elliptical(rx, ry));
          x += dx;
          y += dy;
        default:
          i++;
      }
    }
    return path;
  }

  @override
  bool shouldRepaint(_VerticalGlyph old) => old.vertical != vertical;
}
