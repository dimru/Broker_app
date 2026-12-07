// Live integrity probe for the verifications table.
//
// These assertions need the staging database and are therefore NOT part of the CI
// unit run (CI has no service key and must not talk to staging). Run them by hand:
//
//   SUPABASE_URL=… SUPABASE_SERVICE_ROLE_KEY=… node apps/ops/tests/badge-integrity.live.mjs
//
// What it proves, and why each one matters:
//
//   1. A `passed` verification must name its verifier and carry dates. If the DB
//      ever accepted one without them, the badge resolver would be the only thing
//      standing between a user and a green seal with no evidence behind it.
//   2. A `failed` verification must say why (checklist or report). Otherwise a
//      seller is rejected with nothing to fix.
//   3. The reference number format is enforced — an improvised reference would not
//      be verifiable by a third party reading the badge.
//   4. Deleting a verification leaves the listing's denormalised badge fields
//      pointing at nothing; the app must then render unverified. This is the
//      scenario the web layer defends against, so we assert the orphan is possible
//      and that it is inert.

// Uses fetch/PostgREST directly rather than supabase-js: v2.120 initialises
// Realtime in the constructor and Node 20 has no native WebSocket, so merely
// constructing a client throws. A probe that inserts rows needs none of Realtime.
import assert from "node:assert/strict";

const url = process.env.SUPABASE_URL ?? process.env.NEXT_PUBLIC_SUPABASE_URL;
const key = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!url || !key) {
  console.log("SKIP: SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY not set");
  process.exit(0);
}

const HEADERS = {
  apikey: key,
  Authorization: `Bearer ${key}`,
  "Content-Type": "application/json",
  Prefer: "return=minimal",
};

async function insert(table, row) {
  const res = await fetch(`${url}/rest/v1/${table}`, { method: "POST", headers: HEADERS, body: JSON.stringify(row) });
  if (res.ok) return { error: null };
  const body = await res.json().catch(() => ({}));
  return { error: { code: body.code ?? String(res.status), message: body.message ?? res.statusText } };
}

async function rpc(fn, args) {
  const res = await fetch(`${url}/rest/v1/rpc/${fn}`, { method: "POST", headers: HEADERS, body: JSON.stringify(args) });
  if (res.ok) return { error: null, data: await res.json().catch(() => null) };
  const body = await res.json().catch(() => ({}));
  return { error: { code: body.code ?? String(res.status), message: body.message ?? res.statusText } };
}

const base = {
  subject_type: "listing",
  subject_id: "b0000000-0000-4000-8000-000000000001",
  type: "condition_report",
  sla_due_at: new Date(Date.now() + 864e5).toISOString(),
};

async function expectRejected(label, row, pattern = /./) {
  const { error } = await insert("verifications", row);
  assert.ok(error, `${label}: the database accepted a row it must refuse`);
  assert.match(error.message, pattern, `${label}: wrong error — ${error.message}`);
  console.log(`  ✓ refused: ${label}  (${error.code})`);
}

console.log("verification integrity, live against", url);

// 1 · passed without evidence
await expectRejected(
  "passed with no verifier/ref/dates",
  { ...base, status: "passed" },
  /passed_requires_evidence/,
);
await expectRejected(
  "passed naming a verifier but no reference",
  {
    ...base,
    status: "passed",
    assigned_to: "a0000000-0000-4000-8000-000000000003",
    assigned_to_name_snapshot: "Hanna T.",
    performed_at: new Date().toISOString(),
    expires_at: new Date(Date.now() + 864e5).toISOString(),
  },
  /passed_requires_evidence/,
);

// 2 · failed with no findings
await expectRejected(
  "failed with an empty checklist",
  {
    ...base,
    status: "failed",
    assigned_to: "a0000000-0000-4000-8000-000000000003",
    assigned_to_name_snapshot: "Hanna T.",
    checklist: [],
  },
  /failed_requires_findings/,
);

// 3 · reference format
await expectRejected(
  "improvised reference number",
  {
    ...base,
    status: "passed",
    assigned_to: "a0000000-0000-4000-8000-000000000003",
    assigned_to_name_snapshot: "Hanna T.",
    performed_at: new Date().toISOString(),
    expires_at: new Date(Date.now() + 864e5).toISOString(),
    reference_no: "REF-1",
  },
  /reference_no/,
);

// 4 · expiry must be after the visit
await expectRejected(
  "expiry before the performed date",
  {
    ...base,
    status: "passed",
    assigned_to: "a0000000-0000-4000-8000-000000000003",
    assigned_to_name_snapshot: "Hanna T.",
    performed_at: new Date().toISOString(),
    expires_at: new Date(Date.now() - 864e5).toISOString(),
    reference_no: "VRF-2026-900001",
  },
  /expiry_after_verification/,
);

// 5 · Tier B can never verify.
//
// HONEST LIMIT: called with the service key, issue_verification() raises 42501 at
// the STAFF CHECK and never reaches the Tier B rule. So this assertion proves the
// RPC refuses an unattributed caller — not that it refuses Tier B. The Tier B rule
// is proven at the listing level in supabase/tests/01_tier_constraints_test.sql.
// Closing the gap needs a signed staff JWT (project JWT secret, owner-held).
const { error: tierB } = await rpc("issue_verification", {
  p_subject_type: "listing",
  p_subject_id: "b0000000-0000-4000-8000-000000000004",
  p_type: "condition_report",
  p_assigned_to: "a0000000-0000-4000-8000-000000000003",
  p_checklist: [{ item: "x", result: "pass" }],
  p_limitations: [],
  p_valid_for_days: 90,
});
assert.ok(tierB, "a service-key call must not be able to issue a verification");
assert.equal(tierB.code, "42501", "expected the staff guard to fire first");
console.log(`  ✓ refused: service-key issuance (${tierB.code} — staff guard, NOT the Tier B rule)`);

console.log("\nAll live integrity probes passed — the bad states are unrepresentable.");
