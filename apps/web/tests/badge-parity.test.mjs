// Parity between this app's badge rule and the design-system rule it must match.
//
// packages/ui/src/badge.js is the approved logic (doc 03 §2). The web app has its
// own implementation because it also compares the listing's denormalised fields
// to the evidence row — but the two must agree on the states they can produce,
// or the same listing would look verified on web and unverified in Flutter.
//
// If this test fails, one of the two is wrong. Do not "fix" it by loosening the
// assertion; decide which behaviour is correct and change that side.

import { test } from "node:test";
import assert from "node:assert/strict";
import { resolveBadge, BADGE_STATES } from "../../../packages/ui/src/badge.js";
import { reconcileBadge, badgeState } from "../src/lib/badge-core.mjs";

const NOW = new Date("2026-12-05T12:00:00Z");

const evidence = {
  status: "passed",
  assigned_to_name_snapshot: "Hanna T.",
  performed_at: "2026-12-03T09:00:00Z",
  expires_at: "2027-03-03T09:00:00Z",
  reference_no: "VRF-2026-000123",
  type: "agent_licence",
};

const listing = {
  verification_ref: "VRF-2026-000123",
  verified_at: "2026-12-03T09:00:00Z",
  verification_expires_at: "2027-03-03T09:00:00Z",
};

const uiShape = (v) => ({
  status: v.status,
  assigned_to_name: v.assigned_to_name_snapshot,
  performed_at: v.performed_at,
  expires_at: v.expires_at,
  reference_no: v.reference_no,
  type: v.type,
});

test("both implementations agree: a good record is verified", () => {
  assert.equal(resolveBadge(uiShape(evidence), { now: NOW }).state, "verified");
  assert.equal(badgeState(reconcileBadge(listing, evidence, NOW)), "verified");
});

test("both agree: expired record is expired", () => {
  const old = { ...evidence, expires_at: "2026-12-01T00:00:00Z" };
  assert.equal(resolveBadge(uiShape(old), { now: NOW }).state, "expired");
  assert.equal(badgeState(reconcileBadge(listing, old, NOW)), "expired");
});

test("both agree: no record is unverified", () => {
  assert.equal(resolveBadge(null, { now: NOW }).state, "unverified");
  assert.equal(badgeState(reconcileBadge(listing, null, NOW)), "unverified");
});

test("both agree: incomplete passed record is not verified", () => {
  const incomplete = { ...evidence, assigned_to_name_snapshot: null };
  const ui = resolveBadge(uiShape(incomplete), { now: NOW }).state;
  const web = badgeState(reconcileBadge(listing, incomplete, NOW));
  assert.notEqual(ui, "verified");
  assert.notEqual(web, "verified");
  assert.equal(ui, web, "both must call an incomplete passed record the same thing");
});

test("badgeState only ever returns states from the shared vocabulary", () => {
  for (const issue of ["none", "no_evidence", "mismatch", "expired"]) {
    const s = badgeState({ issue });
    assert.ok(BADGE_STATES.includes(s), `${s} is not a design-system badge state`);
  }
});

test("badgeState refuses to return 'list-sample' — samples are not evidence", () => {
  // list-sample exists only for uicatalog/demo rows and must never be produced by
  // real data reconciliation.
  for (const issue of ["none", "no_evidence", "mismatch", "expired"]) {
    assert.notEqual(badgeState({ issue }), "list-sample");
  }
});
