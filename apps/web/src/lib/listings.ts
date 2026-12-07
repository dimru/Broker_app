// Data access for browsing. Every function degrades to an empty result when the
// environment is unconfigured — a staging deploy with no keys must render an
// honest empty state, not a crash and not placeholder listings.
//
// NOTE: no `select *`. The column list is explicit so that adding a PII column to
// `listings` later cannot leak it through a browse page by accident.

import { serverClient } from "./supabase";
import {
  allInCost,
  reconcileBadge,
  type BadgeEvidence,
  type ListingCardModel,
  type ListingRow,
  type Vertical,
} from "./listing";

const LISTING_COLUMNS = [
  "id",
  "vertical",
  "tier",
  "title",
  "description",
  "price_etb",
  "sub_city",
  "lease_years_remaining",
  "attributes",
  "verified_at",
  "verifier_id",
  "verification_ref",
  "verification_expires_at",
  "published_at",
].join(", ");

const EVIDENCE_COLUMNS = [
  "status",
  "assigned_to_name_snapshot",
  "performed_at",
  "expires_at",
  "reference_no",
  "type",
].join(", ");

/**
 * The evidence sheet needs more than the badge does: what was checked, what was
 * NOT checked, and what the check cost. Selected separately so the browse query
 * (one row per card) stays as small as possible.
 */
const SHEET_COLUMNS = [
  "status",
  "assigned_to_name_snapshot",
  "performed_at",
  "expires_at",
  "reference_no",
  "type",
  "checklist",
  "limitations",
  "report_url",
  "cost_etb",
  "subject_type",
  "subject_id",
].join(", ");

export interface BrowseFilters {
  vertical?: Vertical;
  subCity?: string;
  maxPriceEtb?: number;
  minLeaseYears?: number;
  page?: number;
  pageSize?: number;
}

export interface BrowseResult {
  listings: ListingCardModel[];
  total: number | null;
  configured: boolean;
  error: string | null;
}

/**
 * Public browse query: RLS already restricts to `status = 'active'`.
 * The explicit filter is belt-and-braces so a future policy relaxation does not
 * silently expose drafts here.
 */
export async function browseListings(f: BrowseFilters = {}): Promise<BrowseResult> {
  const sb = serverClient();
  if (!sb) return { listings: [], total: null, configured: false, error: null };

  const pageSize = Math.min(Math.max(f.pageSize ?? 24, 1), 60);
  const page = Math.max(f.page ?? 0, 0);

  let q = sb
    .from("listings")
    .select(LISTING_COLUMNS, { count: "exact" })
    .eq("status", "active")
    .order("published_at", { ascending: false })
    .range(page * pageSize, page * pageSize + pageSize - 1);

  if (f.vertical) q = q.eq("vertical", f.vertical);
  if (f.subCity) q = q.eq("sub_city", f.subCity);
  if (typeof f.maxPriceEtb === "number") q = q.lte("price_etb", f.maxPriceEtb);
  if (typeof f.minLeaseYears === "number") q = q.gte("lease_years_remaining", f.minLeaseYears);

  const { data, count, error } = await q;
  if (error) return { listings: [], total: null, configured: true, error: error.message };

  const rows = (data ?? []) as unknown as ListingRow[];
  const cards = await attachBadges(rows);
  return { listings: cards, total: count ?? null, configured: true, error: null };
}

export async function getListing(id: string): Promise<ListingCardModel | null> {
  const sb = serverClient();
  if (!sb) return null;

  const { data, error } = await sb
    .from("listings")
    .select(LISTING_COLUMNS)
    .eq("id", id)
    .eq("status", "active")
    .maybeSingle();

  if (error || !data) return null;
  const [card] = await attachBadges([data as unknown as ListingRow]);
  return card ?? null;
}

/**
 * Batch-load evidence for the passed rows and reconcile each badge.
 * One extra query per page, keyed on reference_no (indexed, unique), not N+1.
 */
async function attachBadges(rows: ListingRow[]): Promise<ListingCardModel[]> {
  const sb = serverClient();
  if (!sb) return [];

  const refs = rows.map((r) => r.verification_ref).filter((r): r is string => Boolean(r));
  const byRef = new Map<string, BadgeEvidence>();

  if (refs.length > 0) {
    const { data } = await sb
      .from("verifications")
      .select(EVIDENCE_COLUMNS)
      .in("reference_no", refs);
    for (const ev of (data ?? []) as unknown as BadgeEvidence[]) {
      if (ev.reference_no) byRef.set(ev.reference_no, ev);
    }
  }

  return rows.map((r) => {
    const { badge, issue } = reconcileBadge(r, r.verification_ref ? byRef.get(r.verification_ref) ?? null : null);
    const a = (r.attributes ?? {}) as Record<string, unknown>;
    return {
      id: r.id,
      vertical: r.vertical,
      tier: r.tier,
      title: r.title,
      priceEtb: Number(r.price_etb),
      subCity: r.sub_city,
      badge,
      badgeIssue: issue,
      allIn: allInCost(r),
      bedrooms: typeof a.bedrooms === "number" ? a.bedrooms : null,
      furnished: typeof a.furnished === "boolean" ? a.furnished : null,
      leaseYearsRemaining: r.lease_years_remaining,
      description: r.description,
    };
  });
}

/** A checklist finding, as stored inside the verification row. */
export interface Finding {
  item: string;
  result: "pass" | "fail" | "na";
  note?: string;
}

export interface EvidenceSheet extends BadgeEvidence {
  checklist: Finding[] | null;
  limitations: { limitation: string }[] | null;
  report_url: string | null;
  cost_etb: number | null;
  subject_type: string | null;
  subject_id: string | null;
}

/** The evidence sheet: the full verification row behind a badge, or null. */
export async function getEvidence(referenceNo: string): Promise<EvidenceSheet | null> {
  const sb = serverClient();
  if (!sb) return null;
  const { data, error } = await sb
    .from("verifications")
    .select(SHEET_COLUMNS)
    .eq("reference_no", referenceNo)
    .eq("status", "passed")
    .maybeSingle();
  if (error || !data) return null;
  return data as unknown as EvidenceSheet;
}
