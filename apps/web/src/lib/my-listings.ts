// The seller's own listings, read under their session.
//
// This is the first query in apps/web that runs as `authenticated` rather than
// `anon`, and it is the reason `listings_owner_read` exists: RLS returns only rows
// where `owner_id = auth.uid()`, so the `eq("owner_id", …)` below is belt-and-braces
// rather than the actual security boundary. If someone deleted that filter the
// result would be identical — which is the point of doing it in the database.

import { sessionClient } from "./session";
import { reconcileBadge } from "./listing";
import { nextStep, type Vertical } from "./sell-core";

export type SellerStatus = "draft" | "pending_verification" | "active" | "paused" | "sold" | "expired" | "removed";

export interface SellerListing {
  id: string;
  title: string;
  vertical: Vertical;
  tier: "A" | "B";
  status: SellerStatus;
  priceEtb: number;
  subCity: string;
  /** What this listing needs next, in the seller's words. */
  next: { key: string; label: string };
  /** True only when the seal will actually render — same rule as browse. */
  badgeLive: boolean;
  rejectionNote: string | null;
}

const COLUMNS = [
  "id", "title", "vertical", "tier", "status", "price_etb", "sub_city",
  "verification_ref", "verified_at", "verification_expires_at",
].join(", ");

// The same six fields the browse badge uses. Without this join every badge would
// read as absent: reconcileBadge() returns null whenever it has no evidence row,
// by design — a listing must never claim a seal it cannot produce the evidence for.
const EVIDENCE_COLUMNS = [
  "status", "assigned_to_name_snapshot", "performed_at", "expires_at", "reference_no", "type",
].join(", ");

/**
 * The signed-in seller's listings, newest first. Returns an empty list rather than
 * throwing when there is no session — the page decides what to say.
 */
export async function myListings(): Promise<SellerListing[]> {
  const sb = await sessionClient();
  if (!sb) return [];

  const { data: auth } = await sb.auth.getUser();
  if (!auth.user) return [];

  const { data, error } = await sb
    .from("listings")
    .select(COLUMNS)
    .eq("owner_id", auth.user.id)
    .order("created_at", { ascending: false });
  if (error || !data) return [];
  const rows = data as unknown as Record<string, unknown>[];

  // One extra query for the whole page, keyed on the unique reference_no — the same
  // shape as attachBadges() on browse, and not N+1.
  const refs = rows.map((r) => r.verification_ref as string | null).filter((x): x is string => Boolean(x));
  const byRef = new Map<string, Record<string, unknown>>();
  if (refs.length > 0) {
    const ev = await sb.from("verifications").select(EVIDENCE_COLUMNS).in("reference_no", refs);
    for (const e of (ev.data ?? []) as unknown as Record<string, unknown>[]) {
      if (e.reference_no) byRef.set(e.reference_no as string, e);
    }
  }

  // The badge a seller sees on their own listing must be the badge a stranger sees
  // on browse. Both go through reconcileBadge with the real evidence row, so a
  // listing cannot look verified to its owner and unverified to everyone else.
  return rows.map((r) => {
    const status = r.status as SellerStatus;
    const ref = r.verification_ref as string | null;
    const badge = reconcileBadge(
      {
        verification_ref: ref,
        verified_at: r.verified_at as string | null,
        verification_expires_at: r.verification_expires_at as string | null,
      },
      ref ? (byRef.get(ref) as never) ?? null : null,
    );
    return {
      id: r.id as string,
      title: r.title as string,
      vertical: r.vertical as Vertical,
      tier: r.tier as "A" | "B",
      status,
      priceEtb: Number(r.price_etb),
      subCity: r.sub_city as string,
      next: nextStep(r.tier as "A" | "B", status === "active" ? "active" : status === "pending_verification" ? "pending_verification" : "draft"),
      badgeLive: Boolean(badge.badge),
      rejectionNote: null,
    };
  });
}

/**
 * A guard for the page: is this build capable of sessions at all, and does the
 * caller have one? Distinguished deliberately — "you are signed out" and "this
 * build cannot sign anyone in" need different words on screen.
 */
export async function sessionState(): Promise<"unconfigured" | "signed_out" | "signed_in"> {
  const sb = await sessionClient();
  if (!sb) return "unconfigured";
  const { data } = await sb.auth.getUser();
  return data.user ? "signed_in" : "signed_out";
}
