// The product's most protected component (doc 03 §2.1–2.3).
//
// It accepts the reconciled badge model, NOT a boolean. A caller therefore cannot
// write `<VerificationBadge verified />` — there is no such prop. The only way to
// get a green seal is to hand it a stored, attributed, dated verification whose
// reference matches the listing's.
//
// Non-colour redundancy (doc 03 §2): the verified seal is FILLED, has a 3px left
// rule and a ✓; the unverified seal is OUTLINED with a ⚪. Both survive a
// grayscale print, which is a design review gate — colour alone never carries the
// meaning.

import Link from "next/link";
import type { BadgeEvidence } from "@/lib/listing";

type Props = {
  badge: BadgeEvidence | null;
  /** Where the evidence lives, when there is a badge. */
  evidenceHref?: string;
  /** Why a badge is absent, so the label can be honest rather than vague. */
  issue?: "none" | "no_evidence" | "mismatch" | "expired";
  size?: "chip" | "inline";
};

function fmtDate(iso: string): string {
  // Ethiopian users read dd Mmm yyyy; Intl with am-ET gives Amharic month names.
  return new Intl.DateTimeFormat("am-ET", { day: "numeric", month: "short", year: "numeric" }).format(
    new Date(iso),
  );
}

function Check() {
  return (
    <svg className="seal-glyph" width="11" height="11" viewBox="0 0 12 12" fill="none" aria-hidden="true">
      <path
        d="M2.2 6.4l2.4 2.4 5.2-5.6"
        stroke="currentColor"
        strokeWidth="2"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}

function Circle() {
  return (
    <svg className="seal-glyph" width="11" height="11" viewBox="0 0 12 12" fill="none" aria-hidden="true">
      <circle cx="6" cy="6" r="4.5" stroke="currentColor" strokeWidth="1.5" />
    </svg>
  );
}

function Triangle() {
  return (
    <svg className="seal-glyph" width="11" height="11" viewBox="0 0 12 12" fill="none" aria-hidden="true">
      <path d="M6 1.8l4.4 8H1.6l4.4-8z" stroke="currentColor" strokeWidth="1.5" strokeLinejoin="round" />
      <path d="M6 5v2.1" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
    </svg>
  );
}

export function VerificationBadge({ badge, evidenceHref, issue = "none", size = "chip" }: Props) {
  const base = `seal ${size === "inline" ? "seal--inline" : ""}`;

  if (!badge) {
    // Expired is its own state (doc 03 §2: "auto-downgrades to amber … last checked"),
    // and it says when it was last checked rather than just going grey.
    if (issue === "expired") {
      return (
        <span className={`${base} seal--expired`} data-state="expired">
          <Triangle />
          <span className="seal-label">ማረጋገጫው አልፎበታል</span>
        </span>
      );
    }
    const label = issue === "mismatch" ? "ማስረጃ አልተገኘም" : "ያልተረጋገጠ";
    return (
      <span className={`${base} seal--unverified`} data-state="unverified">
        <Circle />
        <span className="seal-label">{label}</span>
      </span>
    );
  }

  const detail = `${badge.assigned_to_name_snapshot} · ${fmtDate(badge.performed_at!)}`;
  const inner = (
    <>
      <Check />
      <span className="seal-label">የተረጋገጠ</span>
      <span className="seal-detail" lang="en">
        {detail}
      </span>
    </>
  );

  return evidenceHref ? (
    <Link className={`${base} seal--verified`} data-state="verified" href={evidenceHref}>
      {inner}
    </Link>
  ) : (
    <span className={`${base} seal--verified`} data-state="verified">
      {inner}
    </span>
  );
}
