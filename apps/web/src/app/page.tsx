import Link from "next/link";
import { ListingCard } from "@/components/ListingCard";
import { browseListings } from "@/lib/listings";
import { VERTICAL_LABELS, type Vertical } from "@/lib/listing";

export const revalidate = 60;

const VERTICALS: Vertical[] = ["rental", "sale", "vehicle", "goods"];

export default async function HomePage() {
  const { listings, configured, error } = await browseListings({ pageSize: 8 });

  return (
    <>
      <section aria-labelledby="hero-title" style={{ marginBottom: "var(--space-8)" }}>
        <h1 id="hero-title">የተረጋገጠ ገበያ · Dessie</h1>
        <p className="muted" style={{ maxWidth: "60ch" }}>
          እያንዳንዱ አረንጓዴ ማህተም ማስረጃውን ይከፍታል፦ ማን እንደተመረመረ፣ መቼ እንደተመረመረ፣ እና የማጣቀሻ ቁጥሩ።
        </p>
        <p className="muted small" lang="en">
          Every green seal opens its evidence: who checked it, when, and its reference number.
        </p>
      </section>

      <section aria-labelledby="verticals-title" style={{ marginBottom: "var(--space-8)" }}>
        <h2 id="verticals-title" className="small muted">
          ምድቦች
        </h2>
        <ul className="grid">
          {VERTICALS.map((v) => (
            <li key={v}>
              <Link className="card" href={`/browse?vertical=${v}`}>
                <h3>{VERTICAL_LABELS[v].am}</h3>
                <span className="place latin" lang="en">
                  {VERTICAL_LABELS[v].en}
                </span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <section aria-labelledby="latest-title">
        <h2 id="latest-title">አዲስ የተለቀቁ</h2>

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
          <p className="notice">
            እስካሁን የተለቀቀ ንብረት የለም። <span lang="en">No published listings yet.</span>
          </p>
        )}
        {listings.length > 0 && (
          <ul className="grid">
            {listings.map((l) => (
              <ListingCard key={l.id} listing={l} />
            ))}
          </ul>
        )}

        <p style={{ marginTop: "var(--space-6)" }}>
          <Link className="action" href="/browse">
            ሁሉንም ይመልከቱ →
          </Link>
        </p>
      </section>
    </>
  );
}
