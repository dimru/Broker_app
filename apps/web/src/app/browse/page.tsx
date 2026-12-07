import Link from "next/link";
import { ListingCard } from "@/components/ListingCard";
import { browseListings, type BrowseFilters } from "@/lib/listings";
import { FIXTURE_SUB_CITIES, VERTICAL_LABELS, type Vertical } from "@/lib/listing";

export const revalidate = 60;

const VERTICALS: Vertical[] = ["rental", "sale", "vehicle", "goods"];

type SearchParams = Record<string, string | string[] | undefined>;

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

  const filters: BrowseFilters = {
    vertical,
    subCity: subCity || undefined,
    maxPriceEtb: Number.isFinite(maxPrice) && maxPrice > 0 ? maxPrice : undefined,
    minLeaseYears: Number.isFinite(minLease) && minLease > 0 ? minLease : undefined,
  };

  const { listings, total, configured, error } = await browseListings(filters);

  const chip = (label: string, href: string, active: boolean) => (
    <li key={href}>
      <Link
        href={href}
        className="chip"
        aria-current={active ? "page" : undefined}
        style={{
          display: "inline-flex",
          alignItems: "center",
          minHeight: 48,
          padding: "0 var(--space-3)",
          borderRadius: "var(--radius-chip)",
          border: "1px solid var(--border-200)",
          background: active ? "var(--surface-0)" : "transparent",
          textDecoration: "none",
          fontWeight: active ? 600 : 400,
        }}
      >
        {label}
      </Link>
    </li>
  );

  return (
    <>
      <h1>ፍለጋ</h1>

      <nav aria-label="Verticals" style={{ marginBottom: "var(--space-4)" }}>
        <ul style={{ display: "flex", gap: "var(--space-2)", listStyle: "none", margin: 0, padding: 0, flexWrap: "wrap" }}>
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
        <label className="field">
          እስከ (ብር)
          <input name="max_price" type="number" min={0} step={1000} inputMode="numeric" defaultValue={one(sp.max_price) ?? ""} />
        </label>
        <label className="field">
          ቢያንስ የሊዝ ዓመት
          <input name="min_lease" type="number" min={0} max={99} inputMode="numeric" defaultValue={one(sp.min_lease) ?? ""} />
        </label>
        <button type="submit">አጣራ</button>
      </form>

      <p className="small muted" aria-live="polite">
        {configured && !error ? (
          <>
            {total === null ? `${listings.length} ውጤቶች` : `${total} ውጤቶች`}
          </>
        ) : null}
      </p>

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
      {configured && !error && listings.length === 0 && (
        <p className="notice">
          በዚህ ማጣሪያ ምንም አልተገኘም። <span lang="en">Nothing matches these filters.</span>
        </p>
      )}

      {listings.length > 0 && (
        <ul className="grid">
          {listings.map((l) => (
            <ListingCard key={l.id} listing={l} />
          ))}
        </ul>
      )}
    </>
  );
}
