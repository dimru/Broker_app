import type { Metadata } from "next";
import Link from "next/link";
import { myListings, sessionState } from "@/lib/my-listings";
import { formatBirr, type ListingStatus } from "@/lib/sell-core";
import { ListingAction } from "@/components/ListingAction";

export const metadata: Metadata = { title: "የእኔ ማስታወቂያዎች" };

// Per-request by definition: whose listings these are depends on the cookie.
export const dynamic = "force-dynamic";

const STATUS_AM: Record<string, string> = {
  draft: "ረቂቅ",
  pending_verification: "በማረጋገጥ ላይ",
  active: "ይታያል",
  paused: "ቆሟል",
  sold: "ተሽጧል",
  expired: "ጊዜው አልቋል",
  removed: "ተወግዷል",
};

export default async function MyPage() {
  const state = await sessionState();

  // Signed out is not an error and must not look like one. It is also the state
  // every visitor is in until OTP lands, so the copy names that plainly instead of
  // pretending a login screen exists.
  if (state !== "signed_in") {
    return (
      <>
        <header className="page-head">
          <span className="hero-eyebrow latin" lang="en">
            Your listings
          </span>
          <h1>የእኔ ማስታወቂያዎች</h1>
        </header>
        <div className="empty">
          <p>
            {state === "unconfigured"
              ? "ይህ ግንባታ ከመረጃ ቋቱ ጋር አልተገናኘም።"
              : "ማስታወቂያዎችዎን ለማየት መግባት ያስፈልጋል።"}
          </p>
          {state === "signed_out" && (
            <>
              <p className="small muted">
                መግቢያው (በስልክ ቁጥር OTP) አሁንም አልተጨመረም። ይህ ገጽ ከመግቢያው በኋላ
                ያለውን ሥራ ያሳያል።
              </p>
              <p className="small muted latin" lang="en">
                Sign-in (phone OTP) is not built yet. This page is the surface that
                exists behind it.
              </p>
            </>
          )}
          <div className="empty-actions">
            <Link className="chip" href="/sell">
              ማስታወቂያ ያስገቡ
            </Link>
            <Link className="chip" href="/browse">
              ፍለጋ
            </Link>
          </div>
        </div>
      </>
    );
  }

  const listings = await myListings();

  return (
    <>
      <header className="page-head">
        <span className="hero-eyebrow latin" lang="en">
          Your listings
        </span>
        <h1>የእኔ ማስታወቂያዎች</h1>
        <p className="muted">
          የእያንዳንዱ ማስታወቂያ ቀጣይ እርምጃ ከዚህ ይታያል።
        </p>
      </header>

      {listings.length === 0 ? (
        <div className="empty">
          <p>እስካሁን ማስታወቂያ የለም።</p>
          <div className="empty-actions">
            <Link className="chip" href="/sell">
              ማስታወቂያ ያስገቡ
            </Link>
          </div>
        </div>
      ) : (
        <ul className="my-list">
          {listings.map((l) => (
            <li key={l.id} className="card">
              <div className="card-body">
                <p className="card-meta">
                  <span className={`status-pill status-${l.status}`}>{STATUS_AM[l.status] ?? l.status}</span>
                  {" · "}
                  {l.subCity}
                  {" · "}
                  <span className="latin" lang="en">
                    Tier {l.tier}
                  </span>
                </p>
                <h2 className="card-title">
                  <Link href={`/listing/${l.id}`}>{l.title}</Link>
                </h2>
                <p className="detail-price latin" lang="en">
                  {formatBirr(l.priceEtb)}
                </p>
                {/* The next step, said plainly, with the action beside it. For a
                    Tier A draft this reads "request verification" and never
                    "publish", because publish_listing() would refuse it (I-L3). */}
                <p className="small muted">
                  ቀጣይ: <strong>{l.next.label}</strong>
                  {l.badgeLive && " · አረንጓዴ ማህተም አለው"}
                </p>
                <ListingAction
                  listingId={l.id}
                  tier={l.tier}
                  status={(l.status === "active"
                    ? "active"
                    : l.status === "pending_verification"
                      ? "pending_verification"
                      : "draft") as ListingStatus}
                />
              </div>
            </li>
          ))}
        </ul>
      )}
    </>
  );
}
