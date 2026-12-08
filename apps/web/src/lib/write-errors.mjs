// The translation layer between Postgres error codes and sentences a seller can act
// on. Plain JS so node:test runs the same function the app runs — the same
// arrangement as validate-issue.mjs in apps/ops. `sell.ts` imports and re-exports
// it; there is exactly one copy.

/** @type {(error: { code?: string, message?: string }) => string} */
export function explainWriteError(error) {
  const code = error.code ?? "";
  if (code === "42501") {
    // RLS refusal. The two realistic causes are a stale token and an owner mismatch.
    return "We couldn't save this under your account. Sign in again and retry.";
  }
  if (code === "23514") return "One of the values isn't allowed. Check the price and lease years.";
  if (code === "23503") return "Your profile is missing, so this can't be saved. Contact support.";
  if (code === "23505") return "You already have a listing with these details.";
  if (code === "PGRST301" || code === "401") return "Your session has expired. Sign in again.";
  return error.message ?? "The listing could not be saved.";
}