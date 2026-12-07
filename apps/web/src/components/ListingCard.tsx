import Link from "next/link";
import { VerificationBadge } from "@/components/VerificationBadge";
import { formatEtb, VERTICAL_LABELS, type ListingCardModel } from "@/lib/listing";

/**
 * Tier A card (doc 03 §2): identical geometry to Tier B — only the trust language
 * differs, so a difference in trust reads as a difference in information rather
 * than in design quality.
 *
 * The all-in line is doc 03 R2: the buyer sees the real upfront cost before the
 * emotion. It is collapsed by default and opens to the full breakdown.
 */
export function ListingCard({ listing }: { listing: ListingCardModel }) {
  const href = `/listing/${listing.id}`;
  const allIn = listing.allIn;

  return (
    <li>
      <Link className="card" href={href}>
        {/* No evidenceHref inside the card: the card IS a link, and an <a> inside
            an <a> is invalid HTML that browsers silently restructure. The card
            lands on the detail page whose evidence sheet is one tap away. */}
        <VerificationBadge badge={listing.badge} issue={listing.badgeIssue} />

        <h3 className="card-title">{listing.title}</h3>

        <div className="card-plate">
          <span className="price">{formatEtb(listing.priceEtb)}</span>
          <span className="price-unit">{VERTICAL_LABELS[listing.vertical].unit}</span>
        </div>

        {allIn && (
          <p className="all-in latin" lang="en">
            ± All-in <b>{formatEtb(allIn.total)}</b> upfront
          </p>
        )}

        <p className="card-meta">
          <span>{listing.subCity}</span>
          <span className="dot" aria-hidden="true">
            ·
          </span>
          <span>{VERTICAL_LABELS[listing.vertical].am}</span>
        </p>
      </Link>
    </li>
  );
}
