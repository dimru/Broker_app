// Pure badge reconciliation — no imports, no Supabase, no JSX.
//
// This file exists separately from listing.ts so that `node --test` can execute
// the EXACT rule the app runs. A test that re-implements the rule proves nothing;
// this is the implementation, and listing.ts re-exports it.
//
// The rule: a listing earns a green seal only when a stored verification row
// exists, is `passed`, names its verifier, carries performed/expires dates, has a
// reference equal to the listing's, and is not expired. Anything else is a
// downgrade — and the downgrade reason is returned so the UI can be specific
// instead of just grey.

/**
 * @typedef {object} BadgeEvidence
 * @property {'requested'|'queued'|'in_progress'|'passed'|'failed'|'expired'|'revoked'} status
 * @property {string|null} assigned_to_name_snapshot
 * @property {string|null} performed_at
 * @property {string|null} expires_at
 * @property {string|null} reference_no
 * @property {string|null} type
 */

/**
 * @typedef {object} ListingBadgeFields
 * @property {string|null} verification_ref
 * @property {string|null} verified_at
 * @property {string|null} verification_expires_at
 */

/**
 * @typedef {'none'|'no_evidence'|'mismatch'|'expired'} BadgeIssue
 * Maps to the same vocabulary as packages/ui/src/badge.js states:
 *   none → verified · no_evidence → unverified · mismatch → failed · expired → expired
 */

/**
 * @param {ListingBadgeFields} listing
 * @param {BadgeEvidence|null} evidence
 * @param {Date} [now]
 * @returns {{ badge: BadgeEvidence|null, issue: BadgeIssue }}
 */
export function reconcileBadge(listing, evidence, now = new Date()) {
  if (!listing || !listing.verification_ref) return { badge: null, issue: "no_evidence" };
  if (!evidence) return { badge: null, issue: "no_evidence" };

  // The listing's denormalised reference and the evidence row must name the same
  // verification. A row pointing at a verification that isn't its own is exactly
  // how a forged badge would look, so it downgrades.
  if (evidence.reference_no !== listing.verification_ref) return { badge: null, issue: "mismatch" };
  if (evidence.status !== "passed") return { badge: null, issue: "mismatch" };

  // Incomplete evidence is a data defect, not a badge (BADGE_STATE.failed in ui).
  if (!evidence.assigned_to_name_snapshot || !evidence.performed_at || !evidence.expires_at) {
    return { badge: null, issue: "mismatch" };
  }

  const expires = new Date(evidence.expires_at);
  if (Number.isNaN(expires.getTime()) || expires <= now) {
    return { badge: null, issue: "expired" };
  }

  return { badge: evidence, issue: "none" };
}

/**
 * Map a reconciliation result to the shared badge vocabulary used by the design
 * system (doc 03 §2). Kept here, not in the component, so parity is testable.
 * @param {{issue: BadgeIssue}} r
 * @returns {'verified'|'expired'|'failed'|'unverified'}
 */
export function badgeState(r) {
  switch (r.issue) {
    case "none":
      return "verified";
    case "expired":
      return "expired";
    case "mismatch":
      return "failed";
    default:
      return "unverified";
  }
}

/**
 * ETB formatting. Amharic uses the ብር suffix; English uses the ISO-style prefix.
 * @param {number} amount
 * @param {'am'|'en'} [locale]
 */
export function formatEtb(amount, locale = "am") {
  const n = new Intl.NumberFormat(locale === "am" ? "am-ET" : "en-ET", {
    maximumFractionDigits: 0,
  }).format(amount);
  return locale === "am" ? `${n} ብር` : `ETB ${n}`;
}
