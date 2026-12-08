"use server";

// Server actions for the sell flow.
//
// The token-in-a-form shape that apps/ops uses was always a stopgap; with session
// cookies there is no token to pass, and `listings_owner_insert` checks
// `owner_id = auth.uid()` against the cookie's JWT. That means the seller id comes
// from the session, never from the payload — a form field can claim any owner it
// likes and RLS will still refuse.
//
// Everything here returns a discriminated result rather than throwing, so the UI can
// say what went wrong. A thrown error in a server action reaches the browser as an
// opaque digest string, which is exactly the thing a seller cannot act on.

import { revalidatePath } from "next/cache";
import { sessionClient, currentUser } from "./session";
import { explainWriteError } from "./write-errors.mjs";
import { validateDraft, type DraftInput } from "./sell-core";

export type SaveResult =
  | { ok: true; listingId: string }
  | { ok: false; kind: "unauthenticated" | "invalid" | "db"; message: string; fields?: Record<string, string> };

/** Save a draft. Status is always 'draft' — see the note in sell.ts about not
 *  conflating "save" with "request verification". */
export async function saveDraft(form: DraftInput): Promise<SaveResult> {
  const user = await currentUser();
  if (!user) {
    return {
      ok: false,
      kind: "unauthenticated",
      message: "መግባት ያስፈልጋል። (Sign-in is required — it lands with phone OTP.)",
    };
  }

  const result = validateDraft(form);
  if (!result.ok) {
    const fields: Record<string, string> = {};
    for (const e of result.errors) fields[e.field] = e.message;
    return { ok: false, kind: "invalid", message: "Check the highlighted fields.", fields };
  }

  const sb = await sessionClient();
  if (!sb) return { ok: false, kind: "db", message: "This build is not configured." };

  // owner_id from the session, never from the caller.
  const { data, error } = await sb
    .from("listings")
    .insert({ owner_id: user.id, status: "draft", ...result.listing })
    .select("id")
    .single();

  if (error) return { ok: false, kind: "db", message: explainWriteError(error) };

  revalidatePath("/my");
  return { ok: true, listingId: (data as { id: string }).id };
}

/** Move a draft into the verification queue. Only the owner can, enforced by RLS. */
export async function askForVerification(listingId: string): Promise<SaveResult> {
  const user = await currentUser();
  if (!user) return { ok: false, kind: "unauthenticated", message: "Sign-in is required." };

  const sb = await sessionClient();
  if (!sb) return { ok: false, kind: "db", message: "This build is not configured." };

  const { error } = await sb
    .from("listings")
    .update({ status: "pending_verification" })
    .eq("id", listingId)
    .eq("owner_id", user.id);

  if (error) return { ok: false, kind: "db", message: explainWriteError(error) };
  revalidatePath("/my");
  return { ok: true, listingId };
}

/** Publish via the RPC. The database re-checks ownership and the live badge. */
export async function publishListing(listingId: string): Promise<SaveResult> {
  const user = await currentUser();
  if (!user) return { ok: false, kind: "unauthenticated", message: "Sign-in is required." };

  const sb = await sessionClient();
  if (!sb) return { ok: false, kind: "db", message: "This build is not configured." };

  const { error } = await sb.rpc("publish_listing", { p_listing_id: listingId });

  if (error) {
    // I-L3 is the refusal a seller will actually meet, and it has a next step.
    if (error.message?.includes("I-L3")) {
      return {
        ok: false,
        kind: "db",
        message: "ይህ ማስታወቂያ ከመታየቱ በፊት በባለሙያ መረጋገጥ ይፈልጋል።",
      };
    }
    return { ok: false, kind: "db", message: explainWriteError(error) };
  }

  revalidatePath("/my");
  revalidatePath("/browse");
  return { ok: true, listingId };
}

// NOTE: a "use server" module may only export async functions. Helper types are
// fine (they are erased), but re-exporting nextStep from here would make the build
// fail — it lives in sell-core and the client imports it directly.
