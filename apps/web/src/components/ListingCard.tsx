import Link from "next/link";
import { VerificationBadge } from "@/components/VerificationBadge";
import { formatEtb, VERTICAL_LABELS, type ListingCardModel } from "@/lib/listing";

export function ListingCard({ listing }: { listing: ListingCardModel }) {
  const href = `/listing/${listing.id}`;
  return (
    <li>
      <Link className="card" href={href}>
        {/* No evidenceHref inside the card: the card IS a link, and an <a> inside
            an <a> is invalid HTML that browsers silently restructure. The card
            already lands on the detail page whose evidence sheet is one tap away. */}
        <VerificationBadge badge={listing.badge} issue={listing.badgeIssue} />
        <h3>{listing.title}</h3>
        <span className="price">{formatEtb(listing.priceEtb)}</span>
        <span className="place">
          {listing.subCity} · {VERTICAL_LABELS[listing.vertical].am}
        </span>
      </Link>
    </li>
  );
}
