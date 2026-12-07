// Issuing a verification — the only path by which a green badge can come into
// existence.
//
// CORRECTED DESIGN (found by testing, not by reading):
// the first version of this module called the RPC with the *service* key. That
// cannot work: `issue_verification()` opens with `if not public.is_staff()`, and
// `is_staff()` is `auth.uid() is not null and …roles`. Under a service key
// `auth.uid()` is NULL — there is no JWT `sub` — so every issuance would have
// raised 42501 "not authorized" no matter how correct the caller was. Worse, if it
// HAD worked it would have meant issuing badges with no attributable human, which
// is precisely the thing the badge exists to prevent.
//
// So this module takes the staff member's **access token** and does everything as
// them:
//   · reading their own roles   → allowed by RLS policy users_select_own
//   · calling issue_verification → allowed to `authenticated`, gated by is_staff()
// No service key is involved. If this module were deleted, the database would still
// refuse a badge from a non-staff token.

import { createClient, type SupabaseClient } from "@supabase/supabase-js";

export type IssueInput = {
  subjectId: string;
  subjectType: "listing" | "property" | "vehicle" | "agent" | "org" | "user";
  type: "id" | "agent_licence" | "title_search" | "condition_report" | "vehicle_inspection" | "business";
  /** Verifier's user id — the named human who actually did the work. */
  verifierId: string;
  validForDays: number;
  checklist: { item: string; result: "pass" | "fail" | "na"; note?: string }[];
  limitations: { limitation: string }[];
  costEtb?: number | null;
  reportUrl?: string | null;
};

export type IssueOutcome =
  | { ok: true; verificationId: string }
  | { ok: false; code: string; message: string };

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Reject bad input in the app, so no half-formed row ever reaches the DB. */
export function validateIssue(i: Partial<IssueInput>): string | null {
  if (!i.subjectId || !UUID.test(i.subjectId)) return "subject_id must be a uuid";
  if (!i.verifierId || !UUID.test(i.verifierId)) return "verifier_id must be a uuid";
  if (!i.subjectType) return "subject_type is required";
  if (!i.type) return "verification type is required";
  if (!Number.isInteger(i.validForDays) || i.validForDays! < 1 || i.validForDays! > 365) {
    return "valid_for_days must be an integer between 1 and 365";
  }
  if (!Array.isArray(i.checklist) || i.checklist.length === 0) {
    return "a checklist with at least one item is required — a badge with no findings is not a verification";
  }
  for (const c of i.checklist) {
    if (!c.item || !["pass", "fail", "na"].includes(c.result)) {
      return "each checklist item needs an item name and result pass|fail|na";
    }
  }
  if (!Array.isArray(i.limitations)) return "limitations must be an array (empty is fine, lying is not)";
  if (i.costEtb != null && (typeof i.costEtb !== "number" || i.costEtb < 0)) return "cost_etb must be >= 0";
  return null;
}

/** A client that acts as the user holding `accessToken`. */
function userClient(accessToken: string): SupabaseClient | null {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";
  if (!url || !anon || !accessToken) return null;
  return createClient(url, anon, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${accessToken}` } },
  });
}

/**
 * Is the token holder staff? Reads their own users row (RLS: users_select_own).
 * Returns the roles so the UI can explain a disabled button instead of just
 * greying it out.
 */
export async function staffCheck(accessToken: string): Promise<{ staff: boolean; roles: string[] }> {
  const sb = userClient(accessToken);
  if (!sb) return { staff: false, roles: [] };
  const { data, error } = await sb.from("users").select("roles").maybeSingle();
  if (error || !data) return { staff: false, roles: [] };
  const roles: string[] = (data as { roles?: string[] }).roles ?? [];
  return { staff: roles.some((r) => ["ops", "verifier", "admin"].includes(r)), roles };
}

/**
 * Issue the verification as the token holder.
 *
 * The database gate is the real one: issue_verification() re-runs is_staff() with
 * this same token. The staffCheck() above exists to fail early with a readable
 * message, not to be trusted.
 */
export async function issueVerification(i: IssueInput, accessToken: string): Promise<IssueOutcome> {
  const bad = validateIssue(i);
  if (bad) return { ok: false, code: "invalid_input", message: bad };

  const sb = userClient(accessToken);
  if (!sb) return { ok: false, code: "not_configured", message: "Supabase URL / anon key not set." };

  const { staff, roles } = await staffCheck(accessToken);
  if (!staff) {
    return {
      ok: false,
      code: "not_staff",
      message: `Only ops/verifier/admin may issue a verification (this account: ${roles.length ? roles.join(", ") : "no roles"}).`,
    };
  }

  const { data, error } = await sb.rpc("issue_verification", {
    p_subject_type: i.subjectType,
    p_subject_id: i.subjectId,
    p_type: i.type,
    p_assigned_to: i.verifierId,
    p_checklist: i.checklist,
    p_limitations: i.limitations,
    p_valid_for_days: i.validForDays,
    p_report_url: i.reportUrl ?? null,
    p_cost_etb: i.costEtb ?? null,
  });

  if (error) {
    const code = (error as { code?: string }).code ?? "rpc_error";
    const map: Record<string, string> = {
      "42501": "not_staff",
      "23505": "already_verified",
      "23514": "tier_b_cannot_be_verified",
      P0002: "subject_not_found",
      "22023": "invalid_argument",
    };
    return { ok: false, code: map[code] ?? code, message: error.message };
  }

  return { ok: true, verificationId: String(data) };
}
