// The browse screen — the app's front door.
//
// Amharic first: the vertical tabs, the empty states and the snapshot notice are in
// Amharic, with the Latin line kept for the products' own name. That is the same
// order the web uses, and doing it the other way here would make the phone feel
// like a translation of the site rather than the same product.

import 'package:flutter/material.dart';

import '../core/listings/browse_source.dart';
import '../core/theme/spacing.dart';
import '../core/theme/tokens.dart';
import 'listing_card.dart';
import 'tibeb_band.dart';

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  late final BrowseSource _source = BrowseSource.load();
  int _tab = 0;

  static const _tabs = <String>['ሁሉም', 'ኪራይ', 'ሽያጭ', 'ተሽከርካሪ', 'ዕቃዎች'];

  List<BrowseRow> get _visible {
    if (_tab == 0) return _source.rows;
    final vertical = switch (_tab) {
      1 => 'rental',
      2 => 'sale',
      3 => 'vehicle',
      4 => 'goods',
      _ => null,
    };
    return _source.rows.where((r) => r.listing.vertical?.name == vertical).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = _visible;

    return Scaffold(
      backgroundColor: WolloNetTokens.surface50,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const TibebBand(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Sp.s5,
                Sp.s4,
                Sp.s5,
                Sp.s2,
              ),
              child: Row(
                children: [
                  Text('WolloNet', style: theme.textTheme.headlineSmall),
                  const Spacer(),
                  Text('ደሴ', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            _TabBar(tabs: _tabs, selected: _tab, onSelect: (i) => setState(() => _tab = i)),
            if (_source.isSnapshot) const _SnapshotNotice(),
            Expanded(
              child: rows.isEmpty
                  ? _Empty(theme: theme)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        Sp.s4,
                        Sp.s3,
                        Sp.s4,
                        Sp.s6,
                      ),
                      itemCount: rows.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: Sp.s3),
                      itemBuilder: (_, i) => ListingCard(row: rows[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.tabs, required this.selected, required this.onSelect});

  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: WolloNetTokens.touchMinTarget,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Sp.s4),
        itemCount: tabs.length,
        separatorBuilder: (context, index) => const SizedBox(width: WolloNetTokens.touchMinGap),
        itemBuilder: (_, i) {
          final active = i == selected;
          return Center(
            child: Semantics(
              selected: active,
              button: true,
              child: InkWell(
                onTap: () => onSelect(i),
                borderRadius: BorderRadius.circular(WolloNetTokens.radiusPill),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Sp.s4,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    // Active tab is ink, not green: green belongs to the seal.
                    color: active ? WolloNetTokens.ink900 : Colors.transparent,
                    borderRadius: BorderRadius.circular(WolloNetTokens.radiusPill),
                    border: active ? null : Border.all(color: WolloNetTokens.border200),
                  ),
                  child: Text(
                    tabs[i],
                    style: TextStyle(
                      fontSize: WolloNetTokens.bodySmallSize + WolloNetTokens.ethiopicSizeDelta,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active ? WolloNetTokens.surface0 : WolloNetTokens.ink600,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Says plainly that these are saved rows. An offline-first app that serves stale
/// data as if it were live is the failure this product exists to avoid, so the
/// notice stays visible rather than appearing once and fading.
class _SnapshotNotice extends StatelessWidget {
  const _SnapshotNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        Sp.s4,
        Sp.s2,
        Sp.s4,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: Sp.s3,
        vertical: Sp.s2,
      ),
      decoration: BoxDecoration(
        color: WolloNetTokens.surface0,
        borderRadius: BorderRadius.circular(WolloNetTokens.radiusChip),
        border: Border.all(color: WolloNetTokens.border200),
      ),
      child: Row(
        children: [
          // Drawn, not an icon font: MaterialIcons is a font asset, and when it
          // is missing the glyph renders as a tofu box in the middle of a
          // sentence about offline data — the worst possible place for a
          // missing font. This dot cannot fail to load.
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: WolloNetTokens.ink400,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: Sp.s2),
          Expanded(
            child: Text(
              'የተቀመጡ ዝርዝሮች · ቀጥታ ግንኙነት ገና አልተያዘም',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(Sp.s6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _EmptyMark(),
              const SizedBox(height: Sp.s3),
              Text('በዚህ ክፍል ማስታወቂያ የለም።',
                  style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: Sp.s2),
              Text(
                'ሌላ ክፍል ሞክሩ ወይም ቆይተው ይመለሱ።',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
}


/// The empty state's mark: a ring, drawn. Same reasoning as the snapshot dot —
/// no icon font to depend on.
class _EmptyMark extends StatelessWidget {
  const _EmptyMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: WolloNetTokens.ink400, width: 1.5),
        ),
      );
}
