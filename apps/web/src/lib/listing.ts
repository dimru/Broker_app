// The listing read model, and the one rule that matters: a listing's badge is
// derived from a stored verification row, never from a flag on the listing.
//
// `listings` carries denormalised badge fields (verified_at, verification_ref,
// verification_expires_at) because that is what makes the browse query cheap.
// They are written only inside issue_verification() (a security-definer
// function). This module still re-checks them against the `verifications` row it
// loads, because a denormalised copy that disagrees with its source is a data
// defect — and a data defect must render as "not verified", never as a green
// check. That is the same posture as packages/ui/src/badge.js resolveBadge(),
// kept in lockstep by tests/badge-parity.test.mjs.

export type Vertical = "rental" | "sale" | "vehicle" | "goods";
export type Tier = "A" | "B";

/** The subset of `verifications` the badge needs. Mirrors resolveBadge's input. */
export interface BadgeEvidence {
  status: "requested" | "queued" | "in_progress" | "passed" | "failed" | "expired" | "revoked";
  assigned_to_name_snapshot: string | null;
  performed_at: string | null;
  expires_at: string | null;
  reference_no: string | null;
  type: string | null;
}

export interface ListingRow {
  id: string;
  vertical: Vertical;
  tier: Tier;
  title: string;
  description: string | null;
  price_etb: number;
  sub_city: string;
  lease_years_remaining: number | null;
  attributes: Record<string, unknown>;
  verified_at: string | null;
  verifier_id: string | null;
  verification_ref: string | null;
  verification_expires_at: string | null;
  published_at: string | null;
}

/**
 * The upfront cost breakdown (doc 03 R2, §4 "show-the-money block").
 *
 * A fee discovered later that was not in this block is a P0 product bug, so it is
 * derived from stored listing attributes only — never invented here. Returns null
 * when the listing does not carry enough to state the cost honestly; the UI then
 * says nothing rather than guessing.
 */
export interface AllInCost {
  advance: number;
  deposit: number;
  utilities: number;
  total: number;
  /** What the total is made of, in the buyer's words. */
  lines: { label: string; amount: number }[];
}

export interface ListingCardModel {
  id: string;
  vertical: Vertical;
  tier: Tier;
  title: string;
  priceEtb: number;
  subCity: string;
  /** Present only when the row's denormalised fields and the evidence agree. */
  badge: BadgeEvidence | null;
  /** Explains a downgrade so the UI can be honest instead of silently grey. */
  badgeIssue: "none" | "no_evidence" | "mismatch" | "expired";
  /** Upfront cost, when the listing states its components. */
  allIn: AllInCost | null;
  bedrooms: number | null;
  furnished: boolean | null;
  leaseYearsRemaining: number | null;
  description: string | null;
}

// The reconciliation rule lives in badge-core.mjs so tests exercise the exact
// code the app runs (see tests/badge.test.mjs). Here we only give it types.
export { reconcileBadge, formatEtb } from "./badge-core.mjs";

/** Sub-cities we seed with. Deliberately not the launch sub-city list (doc 02 §12.4). */
export const FIXTURE_SUB_CITIES = ["Bole", "Yeka", "Kirkos"] as const;

export const VERTICAL_LABELS: Record<Vertical, { am: string; en: string; unit: string }> = {
  rental: { am: "ኪራይ", en: "Rentals", unit: "በወር" },
  sale: { am: "ሽያጭ", en: "For sale", unit: "ጠቅላላ" },
  vehicle: { am: "ተሽከርካሪ", en: "Vehicles", unit: "ጠቅላላ" },
  goods: { am: "ዕቃዎች", en: "Goods", unit: "ጠቅላላ" },
};

function num(v: unknown): number | null {
  const n = typeof v === "string" ? Number(v) : typeof v === "number" ? v : NaN;
  return Number.isFinite(n) ? n : null;
}

/**
 * Build the upfront total from the attributes the listing actually stores.
 *
 * Rentals carry advance_months, deposit and utilities_est. If a rental states no
 * advance and no deposit, there is nothing honest to total, so return null — a
 * confident "± All-in 0" would be worse than silence.
 */
export function allInCost(row: Pick<ListingRow, "attributes" | "price_etb">): AllInCost | null {
  const a = row.attributes ?? {};
  const price = Number(row.price_etb);

  const advanceMonths = num(a.advance_months);
  const deposit = num(a.deposit);
  const utilities = num(a.utilities_est);

  const lines: { label: string; amount: number }[] = [];
  let advance = 0;

  if (advanceMonths !== null && advanceMonths > 0) {
    advance = advanceMonths * price;
    lines.push({ label: `${advanceMonths} months advance`, amount: advance });
  }
  if (deposit !== null && deposit > 0) lines.push({ label: "Deposit", amount: deposit });
  if (utilities !== null && utilities > 0) lines.push({ label: "First month utilities", amount: utilities });

  if (lines.length === 0) return null;
  const total = lines.reduce((s, l) => s + l.amount, 0);
  return { advance, deposit: deposit ?? 0, utilities: utilities ?? 0, total, lines };
}
