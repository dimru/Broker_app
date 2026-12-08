// The sell flow's write path.
//
// The web app's read path is deliberately anon-only (see supabase.ts). Writes are
// the opposite: they must carry the seller's own JWT, because `listings_owner_insert`
// checks `owner_id = auth.uid()` and a service key would write a listing with no
// owner. So this module is the one place in apps/web that accepts an access token,
// and it accepts nothing else — no service key, ever.
//
// What it does NOT do: publish. Publishing is `publish_listing()`, a security-definer
// RPC that re-checks the owner and refuses an unverified Tier A listing (I-L3). A
// draft is the most a seller can create here, which is the correct blast radius for
// a surface that has not been proven against a real session yet.

import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import type { DraftListing, ValidationResult } from "./sell-core";

/** A client that acts as the user holding `accessToken`, or null if unconfigured. */
function userClient(accessToken: string): SupabaseClient | null {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";
  if (!url || !anon || !accessToken) return null;
  return createClient(url, anon, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${accessToken}` } },
  });
}

export type CreateOutcome =
  | { ok: true; listingId: string }
  | { ok: false; code: string; message: string };

/**
 * Insert a validated draft as the signed-in seller. Status is always 'draft':
 * `listings_owner_insert` additionally permits 'pending_verification', but that is
 * a request-for-verification action, not part of saving a draft, and conflating the
 * two would let a seller queue work before they have finished writing.
 */
export async function createDraft(
  accessToken: string,
  result: Extract<ValidationResult, { ok: true }>,
): Promise<CreateOutcome> {
  const sb = userClient(accessToken);
  if (!sb) {
    return { ok: false, code: "unconfigured", message: "Sign-in is not configured in this build." };
  }

  // Read the caller's id from the token rather than from the form. If these ever
  // disagree, RLS refuses the write anyway — but taking it from the token means the
  // two cannot disagree in the first place.
  const { data: auth, error: authError } = await sb.auth.getUser(accessToken);
  if (authError || !auth.user) {
    return { ok: false, code: "unauthenticated", message: "Your session has expired. Sign in again." };
  }

  const row: DraftListing & { owner_id: string; status: "draft" } = {
    owner_id: auth.user.id,
    status: "draft",
    ...result.listing,
  };

  const { data, error } = await sb.from("listings").insert(row).select("id").single();
  if (error) {
    return { ok: false, code: error.code, message: explainWriteError(error) };
  }
  return { ok: true, listingId: (data as { id: string }).id };
}

// The error translation lives in write-errors.mjs so node:test can run the exact
// function the app runs (same pattern as validate-issue.mjs in apps/ops).
export { explainWriteError } from "./write-errors.mjs";
import { explainWriteError } from "./write-errors.mjs";

/**
 * Step a draft into the verification queue. Kept separate from createDraft because
 * it is a different promise to the seller: this one puts their listing in front of
 * a human being.
 */
export async function requestVerification(accessToken: string, listingId: string): Promise<CreateOutcome> {
  const sb = userClient(accessToken);
  if (!sb) return { ok: false, code: "unconfigured", message: "Sign-in is not configured." };

  // `listings_owner_update` permits moving a draft to pending_verification and
  // refuses status 'active' outright — publishing is the RPC's job, not an update.
  const { error } = await sb
    .from("listings")
    .update({ status: "pending_verification" })
    .eq("id", listingId);
  if (error) return { ok: false, code: error.code, message: explainWriteError(error) };
  return { ok: true, listingId };
}

/** Publish via the RPC. The database re-checks ownership and the live badge. */
export async function publish(accessToken: string, listingId: string): Promise<CreateOutcome> {
  const sb = userClient(accessToken);
  if (!sb) return { ok: false, code: "unconfigured", message: "Sign-in is not configured." };

  const { error } = await sb.rpc("publish_listing", { p_listing_id: listingId });
  if (error) {
    // I-L3 is the one refusal a seller will actually hit, and it has a next step.
    if (error.message?.includes("I-L3")) {
      return {
        ok: false,
        code: "needs_verification",
        message: "This listing needs a live verification before it can go live.",
      };
    }
    return { ok: false, code: error.code ?? "unknown", message: explainWriteError(error) };
  }
  return { ok: true, listingId };
}
