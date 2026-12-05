// VerificationBadge logic — the product's most protected component (doc 03 §2.1-2.3).
// Pure functions so the rules are testable without a renderer, in Node or in Flutter parity tests.
//
// The one rule (§1 of the brief): never render a green badge that is not backed by a
// stored, attributed, dated verification record. This module takes the RECORD, not a
// boolean, and refuses to produce a verified view without it.

export const BADGE_STATES = ["verified", "expired", "pending", "failed", "unverified", "list-sample"];

/**
 * @param {object|null} v a verification record or null
 *   { status, assigned_to_name, performed_at, expires_at, reference_no, type, is_sample }
 * @param {{ now?: Date }} [opts]
 * @returns {{ state: string, label: string, icon: string, colour: string, fill: boolean, badgeText: string|null, detail: string|null, tone: string }}
 */
export function resolveBadge(v, opts = {}) {
  const now = opts.now ?? new Date();

  // Tier B / no record: grey outline, circle, never green, never a check (doc 03 §2.2)
  if (!v) return view("unverified");

  // Seed rows are structurally incapable of being 'passed' (DB constraint), but
  // double-guard here so a SAMPLE row can never render as a real badge.
  if (v.is_sample) return view("list-sample");

  switch (v.status) {
    case "passed": {
      if (!v.assigned_to_name || !v.performed_at || !v.expires_at || !v.reference_no) {
        // A passed row missing its evidence is a data defect, not a badge.
        // Render the honest failure state rather than a plausible lie.
        return view("failed", { detail: "Verification record incomplete — not displayed" });
      }
      if (new Date(v.expires_at) <= now) {
        return view("expired", {
          detail: `Verification expired — last checked ${formatDate(v.performed_at)}`,
        });
      }
      return view("verified", {
        detail: `by ${v.assigned_to_name} · Ref ${v.reference_no}`,
      });
    }
    case "queued":
    case "requested":
    case "in_progress":
      return view("pending", { detail: "Verification in progress" });
    case "failed":
    case "revoked":
      return view("failed", { detail: "Verification failed or withdrawn" });
    case "expired":
      return view("expired", {
        detail: v.performed_at ? `Verification expired — last checked ${formatDate(v.performed_at)}` : "Verification expired",
      });
    default:
      return view("failed", { detail: "Unknown verification state" });
  }
}

function view(state, extra = {}) {
  const base = VIEWS[state];
  return { ...base, ...extra };
}

const VIEWS = {
  verified: { state: "verified", label: "VERIFIED", icon: "✓", colour: "#0E7C57", fill: true, badgeText: "VERIFIED", detail: null, tone: "trust" },
  expired: { state: "expired", label: "EXPIRED", icon: "!", colour: "#B54708", fill: false, badgeText: "EXPIRED", detail: null, tone: "caution" },
  pending: { state: "pending", label: "PENDING", icon: "…", colour: "#4B5563", fill: false, badgeText: "PENDING", detail: null, tone: "neutral" },
  failed: { state: "failed", label: "NOT VERIFIED", icon: "✕", colour: "#B42318", fill: false, badgeText: "NOT VERIFIED", detail: null, tone: "danger" },
  unverified: { state: "unverified", label: "UNVERIFIED — listed by seller", icon: "○", colour: "#6B7280", fill: false, badgeText: "UNVERIFIED", detail: "listed by seller", tone: "neutral" },
  "list-sample": { state: "list-sample", label: "SAMPLE", icon: "∅", colour: "#6B7280", fill: false, badgeText: "SAMPLE", detail: "sample data — not a real verification", tone: "sample" },
};

/** Never machine-translate; these are the Amharic source strings (native-speaker review pending). */
export const AMHARIC = {
  verified: "የተረጋገጠ",
  unverified: "ያልተረጋገጠ — በሻጭ የተለጠፈ",
  expired: "ጊዜው ያለፈ",
  pending: "በሂደት ላይ",
  failed: "ያልተረጋገጠ",
};

export function formatDate(iso) {
  // 3 Dec 2026 — locale-independent, matches the doc's badge copy
  const d = new Date(iso);
  const m = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getUTCMonth()];
  return `${d.getUTCDate()} ${m} ${d.getUTCFullYear()}`;
}

export const SIZES = ["sm", "md", "lg"];
