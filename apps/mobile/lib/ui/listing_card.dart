// A listing card. The seal is the loudest thing on it, which is the point.
//
// Layout rules that come from the design system rather than taste:
//   · the badge sits on the same line as the title, so a buyer cannot read the
//     price without passing the seal;
//   · only Tier A cards carry the "± all-in" line — formatAllIn() throws on Tier B
//     precisely so a rendered card cannot imply a guarantee nobody made;
//   · a Tier A card that IS not yet verified still shows the label. The all-in
//     figure is the landlord's promise about money; the seal is ours about
//     checking. They are separate facts and the card keeps them separate.

import 'package:flutter/material.dart';

import '../core/listings/browse_source.dart';
import '../core/money/etb.dart';
import '../core/theme/spacing.dart';
import '../core/theme/tokens.dart';
import 'badge.dart';

class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.row, this.onTap});

  final BrowseRow row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = row.listing;
    final theme = Theme.of(context);
    final allIn = l.allInUpfront;

    return Semantics(
      button: onTap != null,
      child: Material(
        color: WolloNetTokens.surface0,
        borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
          child: Container(
            padding: const EdgeInsets.all(Sp.s4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
              border: Border.all(color: WolloNetTokens.border200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        l.title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: Sp.s2),
                    Seal(state: row.badge),
                  ],
                ),
                const SizedBox(height: Sp.s2),
                Text(
                  formatEtb(l.priceEtb),
                  style: const TextStyle(
                    fontSize: WolloNetTokens.priceSize,
                    fontWeight: FontWeight.w700,
                    color: WolloNetTokens.ink900,
                    height: 1.2,
                  ),
                ),
                if (l.isTierA && allIn != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    formatAllIn(amount: allIn, tier: l.tier),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WolloNetTokens.ink600,
                    ),
                  ),
                ],
                const SizedBox(height: Sp.s2),
                Row(
                  children: [
                    if (l.vertical != null)
                      _Meta(text: l.vertical!.labelAm),
                    const _Dot(),
                    _Meta(text: l.subCity),
                    if (l.bedrooms != null) ...[
                      const _Dot(),
                      _Meta(text: '${l.bedrooms} መኝታ'),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Flexible(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall,
          overflow: TextOverflow.ellipsis,
        ),
      );
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6),
        child: Text('·', style: TextStyle(color: WolloNetTokens.ink400)),
      );
}
