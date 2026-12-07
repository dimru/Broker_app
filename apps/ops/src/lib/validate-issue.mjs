// Validation for a verification issuance — plain ESM, no types, no imports.
//
// This lives in .mjs (not .ts) so node:test can load it with zero toolchain.
// issue.ts imports it and re-exports it, so the app and the tests run the SAME
// function. Nothing here is duplicated between a "test copy" and the shipped code.
//
// The rule it enforces: a verification request must be specific enough that the
// resulting badge is meaningful. No verifier information means no attributable
// human; no checklist means nothing was checked.

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * @typedef {object} IssueInput
 * @property {string} subjectId
 * @property {'listing'|'property'|'vehicle'|'agent'|'org'|'user'} subjectType
 * @property {'id'|'agent_licence'|'title_search'|'condition_report'|'vehicle_inspection'|'business'} type
 * @property {string} verifierId
 * @property {number} validForDays
 * @property {{item: string, result: 'pass'|'fail'|'na', note?: string}[]} checklist
 * @property {{limitation: string}[]} limitations
 * @property {number|null} [costEtb]
 * @property {string|null} [reportUrl]
 */

/**
 * @param {Partial<IssueInput>} i
 * @returns {string|null} a human-readable reason, or null when valid
 */
export function validateIssue(i) {
  if (!i || !i.subjectId || !UUID.test(i.subjectId)) return "subject_id must be a uuid";
  if (!i.verifierId || !UUID.test(i.verifierId)) return "verifier_id must be a uuid";
  if (!i.subjectType) return "subject_type is required";
  if (!i.type) return "verification type is required";
  if (!Number.isInteger(i.validForDays) || i.validForDays < 1 || i.validForDays > 365) {
    return "valid_for_days must be an integer between 1 and 365";
  }
  if (!Array.isArray(i.checklist) || i.checklist.length === 0) {
    return "a checklist with at least one item is required — a badge with no findings is not a verification";
  }
  for (const c of i.checklist) {
    if (!c || !c.item || !["pass", "fail", "na"].includes(c.result)) {
      return "each checklist item needs an item name and result pass|fail|na";
    }
  }
  if (!Array.isArray(i.limitations)) return "limitations must be an array (empty is fine, lying is not)";
  if (i.costEtb != null && (typeof i.costEtb !== "number" || i.costEtb < 0)) return "cost_etb must be >= 0";
  return null;
}

/** The three staff roles, in one place so app and tests cannot drift. */
export const STAFF_ROLES = ["ops", "verifier", "admin"];
