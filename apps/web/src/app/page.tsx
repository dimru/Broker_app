import Link from "next/link";
import { ListingCard } from "@/components/ListingCard";
import { browseListings } from "@/lib/listings";
import { VERTICAL_LABELS, type Vertical } from "@/lib/listing";
import { Smoke } from "@/components/Smoke";
import { TibebBand } from "@/components/Tibeb";

export const revalidate = 60;

const VERTICALS: Vertical[] = ["rental", "sale", "vehicle", "goods"];

/** Four line glyphs for the tiles — drawn, not iconographic clip-art. */
const GLYPHS: Record<Vertical, string> = {
  rental: "M4 34V16l12-8 12 8v18M10 34V22h12v12",
  sale: "M5 20L17 6l12 14M8 19v15h18V19M15 34v-9h4v9",
  vehicle: "M4 26l3-8h16l4 8v7H4zM9 33a2.5 2.5 0 100-5 2.5 2.5 0 000 5zm15 0a2.5 2.5 0 100-5 2.5 2.5 0 000 5z",
  goods: "M6 12h18l2 22H4zM11 18v-5a5 5 0 0110 0v5",
};

export default async function HomePage() {
  const { listings, configured, error } = await browseListings({ pageSize: 6 });
  const verified = listings.filter((l) => l.badge?.status === "passed").length;

  return (
    <>
      <div className="tibeb-top" aria-hidden="true">
        <TibebBand height={26} opacity={0.5} />
      </div>

      <section className="hero" aria-labelledby="hero-title">
        <div className="hero-content">
          <span className="hero-eyebrow latin" lang="en">
            Dessie · Amhara
          </span>
          <h1 id="hero-title">የተረጋገጠ ገበያ</h1>
          <p className="hero-lede">
            እያንዳንዱ አረንጓዴ ማህተም ማስረጃውን ይከፍታል፦ ማን እንደመረመረ፣ መቼ እንደመረመረ፣ እና ምን <em>እንዳልተመረመረ</em>።
          </p>
        </div>

        {/* Atmosphere only: tella smoke drifting across the plate. Not a photo
            standing in for a place we have not photographed — an abstraction that
            says "Wollo" without pretending to be evidence of anything. */}
        <div className="hero-plate" aria-hidden="true">
          <Smoke className="smoke" />
          <span className="hero-plate-label latin" lang="en">
            Tella smoke · Wollo
          </span>
        </div>

        <dl className="hero-proof">
          <div>
            <dt className="latin" lang="en">
              Listings
            </dt>
            <dd>{listings.length}</dd>
          </div>
          <div>
            <dt className="latin" lang="en">
              Verified
            </dt>
            <dd>{verified}</dd>
          </div>
          <div>
            <dt className="latin" lang="en">
              Names on every seal
            </dt>
            <dd>100%</dd>
          </div>
        </dl>
      </section>

      <section aria-labelledby="verticals-title" className="section">
        <div className="section-head">
          <h2 id="verticals-title">ምድቦች</h2>
          <span className="section-kicker latin" lang="en">
            Browse by vertical
          </span>
        </div>
        <ul className="tiles">
          {VERTICALS.map((v) => (
            <li key={v}>
              <Link className="tile" href={`/browse?vertical=${v}`}>
                <svg className="tile-glyph" viewBox="0 0 34 40" aria-hidden="true">
                  <path d={GLYPHS[v]} fill="none" stroke="currentColor" strokeWidth="2" strokeLinejoin="round" strokeLinecap="round" />
                </svg>
                <span className="tile-name">{VERTICAL_LABELS[v].am}</span>
                <span className="tile-en" lang="en">
                  {VERTICAL_LABELS[v].en}
                </span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <section aria-labelledby="latest-title">
        <div className="section-head">
          <h2 id="latest-title">አዲስ የተለቀቁ</h2>
          <Link href="/browse">ሁሉንም ይመልከቱ →</Link>
        </div>

        {!configured && (
          <p className="notice">
            ውቅር አልተጫነም። <span lang="en">Supabase keys are not set for this deploy — nothing to show yet.</span>
          </p>
        )}
        {configured && error && (
          <p className="notice">
            መረጃ ማንበብ አልተቻለም። <span lang="en">Query failed: {error}</span>
          </p>
        )}
        {configured && !error && listings.length === 0 && (
          /* Doc 03 R5: every dead end has a human. Not "contact support". */
          <div className="empty">
            <h3>እስካሁን የተለቀቀ ንብረት የለም።</h3>
            <p className="latin" lang="en">
              Nothing published yet. New listings appear here as soon as an owner publishes and ops completes the
              check.
            </p>
            <div className="empty-actions">
              <Link className="doc-link" href="/browse">
                ፍለጋን ይክፈቱ
              </Link>
              <a className="doc-link" href="tel:+251910000000">
                ይደውሉ · +251 91 000 0000
              </a>
            </div>
          </div>
        )}
        {listings.length > 0 && (
          <ul className="grid">
            {listings.map((l) => (
              <ListingCard key={l.id} listing={l} />
            ))}
          </ul>
        )}
      </section>
    </>
  );
}
