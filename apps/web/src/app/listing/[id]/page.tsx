import Link from "next/link";
import { notFound } from "next/navigation";
import { VerificationBadge } from "@/components/VerificationBadge";
import { getListing } from "@/lib/listings";
import { getEvidence } from "@/lib/listings";
import { formatEtb, VERTICAL_LABELS } from "@/lib/listing";

export const revalidate = 60;

export default async function ListingPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const listing = await getListing(id);
  if (!listing) notFound();

  const evidence = listing.badge ? await getEvidence(listing.badge.reference_no!) : null;

  return (
    <article>
      <p className="small">
        <Link href={`/browse?vertical=${listing.vertical}`}>← {VERTICAL_LABELS[listing.vertical].am}</Link>
      </p>

      <VerificationBadge
        badge={listing.badge}
        issue={listing.badgeIssue}
        evidenceHref={listing.badge ? "#evidence" : undefined}
        size="inline"
      />

      <h1 style={{ marginTop: "var(--space-2)" }}>{listing.title}</h1>
      <p className="price latin" style={{ fontSize: 24 }}>
        {formatEtb(listing.priceEtb)}
      </p>
      <p className="muted">{listing.subCity}</p>

      {/*
       * The evidence sheet (doc 03 §2.3). It renders ONLY from the stored row.
       * If the listing carries a reference but the row is missing, the page says
       * so plainly — it does not fall back to the denormalised listing fields.
       */}
      <section id="evidence" aria-labelledby="evidence-title" className="panel" style={{ marginTop: "var(--space-6)" }}>
        <h2 id="evidence-title">ማስረጃ</h2>
        {listing.badge && evidence ? (
          <dl className="evidence">
            <dt>የተመረመረው ሰው</dt>
            <dd>{evidence.assigned_to_name_snapshot}</dd>
            <dt>የተመረመረበት ቀን</dt>
            <dd>{new Intl.DateTimeFormat("am-ET", { dateStyle: "long" }).format(new Date(evidence.performed_at!))}</dd>
            <dt>የሚያልቅበት ቀን</dt>
            <dd>{new Intl.DateTimeFormat("am-ET", { dateStyle: "long" }).format(new Date(evidence.expires_at!))}</dd>
            <dt>የማጣቀሻ ቁጥር</dt>
            <dd className="latin">{evidence.reference_no}</dd>
          </dl>
        ) : listing.badgeIssue === "expired" ? (
          <p className="notice">
            ማረጋገጫው አልፎበታል። <span lang="en">This listing&apos;s verification has expired and is not being displayed as verified.</span>
          </p>
        ) : listing.badgeIssue === "mismatch" ? (
          <p className="notice">
            የማስረጃው መረጃ አይገናኝም። <span lang="en">The listing points at a verification record that does not match. Not shown as verified.</span>
          </p>
        ) : (
          <p className="muted">
            ይህ ንብረት አልተረጋገጠም። <span lang="en">This listing is unverified — no evidence to show.</span>
          </p>
        )}
      </section>
    </article>
  );
}
