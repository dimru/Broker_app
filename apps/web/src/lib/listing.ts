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
}

// The reconciliation rule lives in badge-core.mjs so tests exercise the exact
// code the app runs (see tests/badge.test.mjs). Here we only give it types.
export { reconcileBadge, formatEtb } from "./badge-core.mjs";

/** Sub-cities we seed with. Deliberately not the launch sub-city list (doc 02 §12.4). */
export const FIXTURE_SUB_CITIES = ["Bole", "Yeka", "Kirkos"] as const;

export const VERTICAL_LABELS: Record<Vertical, { am: string; en: string }> = {
  rental: { am: "ኪራይ", en: "Rentals" },
  sale: { am: "ሽያጭ", en: "For sale" },
  vehicle: { am: "ተሽከርካሪ", en: "Vehicles" },
  goods: { am: "ዕቃዎች", en: "Goods" },
};
