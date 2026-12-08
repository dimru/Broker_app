// ListingCard — geometry identical to the web (doc 03 §2.4), only the trust
// language differs between Tier A and Tier B.
//
// The all-in line is doc 03 R2: the buyer sees the real upfront cost before the
// emotion. It is shown when the listing states its components and is null
// otherwise; the card never fills the gap with a guess.

import "package:flutter/material.dart";

import "../core/listing/listing_card.dart";
import "../core/money/etb.dart";
import "../core/theme/tokens.dart";
import "theme.dart";
import "verification_badge.dart";

class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing, this.onTap});

  final ListingCardModel listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = verticalLabels[listing.vertical]!;
    final allIn = listing.allIn;

    return Semantics(
      button: onTap != null,
      label:
          "${listing.title}. ${formatEtb(listing.priceEtb)} ${label.unit}. ${listing.subCity}.",
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
        child: Container(
          padding: const EdgeInsets.all(WolloNetTokens.space4),
          decoration: BoxDecoration(
            color: WolloNetTokens.surface0,
            border: Border.all(color: WolloNetTokens.border200),
            borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VerificationBadge(
                  badge: listing.badge, issue: listing.badgeIssue),
              const SizedBox(height: WolloNetTokens.space3),
              Text(
                listing.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: bodyStyle(
                  size: WolloNetTokens.bodySize,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: WolloNetTokens.space2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    formatEtb(listing.priceEtb),
                    style: latinStyle(
                      size: WolloNetTokens.priceSize,
                      weight: FontWeight.w700,
                      color: WolloNetTokens.ink900,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label.unit,
                    style: bodyStyle(
                      size: WolloNetTokens.bodySmallSize,
                      color: WolloNetTokens.ink600,
                    ),
                  ),
                ],
              ),
              if (allIn != null) ...[
                const SizedBox(height: WolloNetTokens.space1),
                Text.rich(
                  TextSpan(
                    style: latinStyle(
                      size: WolloNetTokens.bodySmallSize,
                      color: WolloNetTokens.ink600,
                    ),
                    children: [
                      const TextSpan(text: "± All-in "),
                      TextSpan(
                        text: formatEtb(allIn.total),
                        style: latinStyle(
                          size: WolloNetTokens.bodySmallSize,
                          weight: FontWeight.w700,
                          color: WolloNetTokens.ink900,
                        ),
                      ),
                      const TextSpan(text: " upfront"),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: WolloNetTokens.space2),
              Text(
                "${listing.subCity} · ${label.am}",
                style: bodyStyle(
                  size: WolloNetTokens.bodySmallSize,
                  color: WolloNetTokens.ink600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
