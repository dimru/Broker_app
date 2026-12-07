import Link from "next/link";
import { ListingCard } from "@/components/ListingCard";
import { browseListings, type BrowseFilters } from "@/lib/listings";
import { FIXTURE_SUB_CITIES, VERTICAL_LABELS, type Vertical } from "@/lib/listing";
import { TOPO_PATH, TOPO_VIEWBOX } from "@/lib/topo-path";

export const revalidate = 60;

const VERTICALS: Vertical[] = ["rental", "sale", "vehicle", "goods"];

type SearchParams = Record<string, string | string[] | undefined>;

/** Never surface a raw search param in a heading: it comes from the URL. */
function one(v: string | string[] | undefined): string | undefined {
  return Array.isArray(v) ? v[0] : v;
}

export default async function BrowsePage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const sp = await searchParams;
  const verticalRaw = one(sp.vertical);
  const vertical = VERTICALS.includes(verticalRaw as Vertical) ? (verticalRaw as Vertical) : undefined;
  const subCity = one(sp.sub_city);
  const maxPrice = Number(one(sp.max_price));
  const minLease = Number(one(sp.min_lease));
  const sort = one(sp.sort);

  const filters: BrowseFilters = {
    vertical,
    subCity: subCity || undefined,
    maxPriceEtb: Number.isFinite(maxPrice) && maxPrice > 0 ? maxPrice : undefined,
    minLeaseYears: Number.isFinite(minLease) && minLease > 0 ? minLease : undefined,
  };

  const { listings, total, configured, error } = await browseListings(filters);

  // Sorting happens on the page, over the page's own rows. There is no server-side
  // sort because with a handful of fixtures it would be a lie about scale; this is
  // marked so a reader knows where the work happens.
  const rows = [...listings];
  if (sort === "price_asc") rows.sort((a, b) => a.priceEtb - b.priceEtb);
  if (sort === "price_desc") rows.sort((a, b) => b.priceEtb - a.priceEtb);
  if (sort === "verified") rows.sort((a, b) => Number(Boolean(b.badge)) - Number(Boolean(a.badge)));

  const chip = (label: string, href: string, active: boolean) => (
    <li key={href}>
      <Link href={href} className="chip" aria-current={active ? "page" : undefined}>
        {label}
      </Link>
    </li>
  );

  const heading = vertical ? VERTICAL_LABELS[vertical].am : "ፍለጋ";
  const count = configured && !error ? (total ?? rows.length) : null;

  return (
    <>
      <header className="page-head">
        <span className="hero-eyebrow latin" lang="en">
          {vertical ? VERTICAL_LABELS[vertical].en : "All categories"}
        </span>
        <div className="page-head-row">
          <h1 style={{ margin: 0 }}>{heading}</h1>
          {count !== null && (
            <p className="muted small" aria-live="polite" style={{ margin: 0 }}>
              {count} ውጤቶች
            </p>
          )}
        </div>
      </header>

      <nav aria-label="Verticals">
        <ul className="chips">
          {chip("ሁሉም", "/browse", !vertical)}
          {VERTICALS.map((v) => chip(VERTICAL_LABELS[v].am, `/browse?vertical=${v}`, vertical === v))}
        </ul>
      </nav>

      <form className="filters" method="get" action="/browse">
        {vertical && <input type="hidden" name="vertical" value={vertical} />}
        <label className="field">
          ክፍለ ከተማ
          <select name="sub_city" defaultValue={subCity ?? ""}>
            <option value="">ሁሉም</option>
            {FIXTURE_SUB_CITIES.map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </select>
        </label>
        <label className="field field--wide">
          እስከ (ብር)
          <input name="max_price" type="number" min={0} step={1000} inputMode="numeric" defaultValue={one(sp.max_price) ?? ""} />
        </label>
        <label className="field field--wide">
          ቢያንስ የሊዝ ዓመት
          <input name="min_lease" type="number" min={0} max={99} inputMode="numeric" defaultValue={one(sp.min_lease) ?? ""} />
        </label>
        <label className="field">
          ቅደም ተከተል
          <select name="sort" defaultValue={sort ?? ""}>
            <option value="">አዲስ</option>
            <option value="price_asc">ዝቅተኛ ዋጋ</option>
            <option value="price_desc">ከፍተኛ ዋጋ</option>
            <option value="verified">የተረጋገጡ መጀመሪያ</option>
          </select>
        </label>
        <button type="submit" className="primary">
          አጣራ
        </button>
      </form>

      {!configured && (
        <p className="notice">
          ውቅር አልተጫነም። <span lang="en">Supabase keys are not set for this deploy.</span>
        </p>
      )}
      {configured && error && (
        <p className="notice">
          መረጃ ማንበብ አልተቻለም። <span lang="en">Query failed: {error}</span>
        </p>
      )}

      {/* Empty state with a human exit (doc 03 R5) — never "contact support". */}
      {configured && !error && rows.length === 0 && (
        <div className="empty">
          <h3>በዚህ ማጣሪያ ምንም አልተገኘም።</h3>
          <p className="latin" lang="en">
            Nothing matches these filters. Widen the price, or ask us — a person answers.
          </p>
          <div className="empty-actions">
            <Link className="doc-link" href="/browse">
              ማጣሪያዎችን አጽዳ
            </Link>
            <a className="doc-link" href="tel:+251910000000">
              ይደውሉ · +251 91 000 0000
            </a>
          </div>
        </div>
      )}

      {rows.length > 0 && (
        <ul className="grid">
          {rows.map((l) => (
            <ListingCard key={l.id} listing={l} />
          ))}
        </ul>
      )}
    </>
  );
}
