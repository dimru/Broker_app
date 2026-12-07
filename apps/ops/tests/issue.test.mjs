// Validation is the only part of the ops console that can run without a live
// database, and it is the part that decides whether a malformed verification can
// be attempted at all. The RPC's own refusals are covered by pgTAP (issue_verification
// is exercised in supabase/tests/) and by the live staging run recorded in
// docs/gate-4-ops-console.md.
//
// These tests import the REAL module. The Supabase import is fine here because the
// functions under test never construct a client.

import { test } from "node:test";
import assert from "node:assert/strict";

// Imports the validator module directly: no loader, no transpile, no copy.
// src/lib/issue.ts imports this same file and re-exports it for the app, so the
// tests and production cannot diverge.
const mod = await import("../src/lib/validate-issue.mjs");

const { validateIssue } = mod;

const good = {
  subjectId: "b0000000-0000-4000-8000-000000000001",
  subjectType: "listing",
  type: "condition_report",
  verifierId: "a0000000-0000-4000-8000-000000000003",
  validForDays: 90,
  checklist: [
    { item: "water", result: "pass", note: "tank present" },
    { item: "walls", result: "pass" },
  ],
  limitations: [{ limitation: "no structural survey" }],
};

test("a complete, well-formed request passes", () => {
  assert.equal(validateIssue(good), null);
});

test("subject and verifier must be uuids", () => {
  assert.match(validateIssue({ ...good, subjectId: "123" }) ?? "", /subject_id/);
  assert.match(validateIssue({ ...good, verifierId: "not-a-uuid" }) ?? "", /verifier_id/);
});

test("valid_for_days is bounded 1..365 — a badge cannot be eternal", () => {
  for (const d of [0, -1, 366, 1000]) {
    assert.ok(validateIssue({ ...good, validForDays: d }), `${d} must be rejected`);
  }
  for (const d of [1, 90, 365]) {
    assert.equal(validateIssue({ ...good, validForDays: d }), null, `${d} must be accepted`);
  }
  assert.ok(validateIssue({ ...good, validForDays: 1.5 }), "fractional days rejected");
});

test("an empty checklist is refused — a badge with no findings is not a verification", () => {
  assert.match(validateIssue({ ...good, checklist: [] }) ?? "", /checklist/);
});

test("checklist results are constrained to pass|fail|na", () => {
  assert.ok(validateIssue({ ...good, checklist: [{ item: "x", result: "maybe" }] }), "unknown result rejected");
  for (const r of ["pass", "fail", "na"]) {
    assert.equal(validateIssue({ ...good, checklist: [{ item: "x", result: r }] }), null, `${r} accepted`);
  }
});

test("a checklist item with no name is refused", () => {
  assert.ok(validateIssue({ ...good, checklist: [{ item: "", result: "pass" }] }));
});

test("negative cost is refused; zero and null are fine", () => {
  assert.ok(validateIssue({ ...good, costEtb: -1 }));
  assert.equal(validateIssue({ ...good, costEtb: 0 }), null);
  assert.equal(validateIssue({ ...good, costEtb: null }), null);
});

test("limits are optional but must be an array when present", () => {
  assert.equal(validateIssue({ ...good, limitations: [] }), null);
  assert.ok(validateIssue({ ...good, limitations: "none" }));
});

test("subject_type and type are required", () => {
  const { subjectType, ...noSubject } = good;
  const { type, ...noType } = good;
  assert.ok(validateIssue(noSubject));
  assert.ok(validateIssue(noType));
});
