// Types for badge-core.mjs (plain ESM so node:test can load it directly).
export type BadgeIssue = "none" | "no_evidence" | "mismatch" | "expired";

export interface BadgeEvidence {
  status: "requested" | "queued" | "in_progress" | "passed" | "failed" | "expired" | "revoked";
  assigned_to_name_snapshot: string | null;
  performed_at: string | null;
  expires_at: string | null;
  reference_no: string | null;
  type: string | null;
}

export interface ListingBadgeFields {
  verification_ref: string | null;
  verified_at?: string | null;
  verification_expires_at?: string | null;
}

export function reconcileBadge(
  listing: ListingBadgeFields | null,
  evidence: BadgeEvidence | null,
  now?: Date,
): { badge: BadgeEvidence | null; issue: BadgeIssue };

export function badgeState(r: { issue: BadgeIssue }): "verified" | "expired" | "failed" | "unverified";
export function formatEtb(amount: number, locale?: "am" | "en"): string;
