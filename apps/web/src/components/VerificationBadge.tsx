// The product's most protected component (doc 03 §2.1–2.3).
//
// It accepts the reconciled badge model, NOT a boolean. A caller therefore cannot
// write `<VerificationBadge verified />` — there is no such prop. The only way to
// get a green seal is to hand it a stored, attributed, dated verification whose
// reference matches the listing's.
//
// States and their glyphs (doc 03 §2.2): grey outline + circle = unverified,
// never filled, never a check; green check = verified only.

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

export function VerificationBadge({ badge, evidenceHref, issue = "none", size = "chip" }: Props) {
  const cls = `badge ${size === "inline" ? "badge-inline" : ""}`;

  if (!badge) {
    const label =
      issue === "expired"
        ? "ማረጋገጫው አልፎበታል"
        : issue === "mismatch"
          ? "ማስረጃ አልተገኘም"
          : "ያልተረጋገጠ";
    return (
      <span className={`${cls} badge-unverified`} data-state="unverified">
        <svg aria-hidden="true" width="12" height="12" viewBox="0 0 12 12" fill="none">
          <circle cx="6" cy="6" r="4.5" stroke="currentColor" strokeWidth="1.5" />
        </svg>
        <span>{label}</span>
      </span>
    );
  }

  const detail = `${badge.assigned_to_name_snapshot} · ${fmtDate(badge.performed_at!)}`;
  const inner = (
    <>
      <svg aria-hidden="true" width="12" height="12" viewBox="0 0 12 12" fill="none">
        <path
          d="M2.2 6.4l2.4 2.4 5.2-5.6"
          stroke="currentColor"
          strokeWidth="1.8"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      </svg>
      <span>የተረጋገጠ</span>
      <span className="badge-detail">· {detail}</span>
    </>
  );

  return evidenceHref ? (
    <Link className={`${cls} badge-verified`} data-state="verified" href={evidenceHref}>
      {inner}
    </Link>
  ) : (
    <span className={`${cls} badge-verified`} data-state="verified">
      {inner}
    </span>
  );
}
