// Tests for the rule that decides whether a green seal appears.
// The module under test is the SAME file the app imports (src/lib/badge-core.mjs),
// not a re-implementation.

import { test } from "node:test";
import assert from "node:assert/strict";
import { reconcileBadge, badgeState, formatEtb } from "../src/lib/badge-core.mjs";

const NOW = new Date("2026-12-05T12:00:00Z");

const goodEvidence = {
  status: "passed",
  assigned_to_name_snapshot: "Hanna T.",
  performed_at: "2026-12-03T09:00:00Z",
  expires_at: "2027-03-03T09:00:00Z",
  reference_no: "VRF-2026-000123",
  type: "agent_licence",
};

const goodListing = {
  verification_ref: "VRF-2026-000123",
  verified_at: "2026-12-03T09:00:00Z",
  verification_expires_at: "2027-03-03T09:00:00Z",
};

test("a complete, current, matching verification renders verified", () => {
  const r = reconcileBadge(goodListing, goodEvidence, NOW);
  assert.equal(r.issue, "none");
  assert.equal(badgeState(r), "verified");
  assert.equal(r.badge.reference_no, "VRF-2026-000123");
});

test("no reference on the listing → unverified, even if evidence is supplied", () => {
  const r = reconcileBadge({ verification_ref: null }, goodEvidence, NOW);
  assert.equal(r.issue, "no_evidence");
  assert.equal(badgeState(r), "unverified");
});

test("a reference with no evidence row → unverified (never trust the denormalised copy)", () => {
  const r = reconcileBadge(goodListing, null, NOW);
  assert.equal(r.issue, "no_evidence");
  assert.equal(badgeState(r), "unverified");
});

test("evidence whose reference differs from the listing's → failed, not verified", () => {
  const other = { ...goodEvidence, reference_no: "VRF-2026-000999" };
  const r = reconcileBadge(goodListing, other, NOW);
  assert.equal(r.issue, "mismatch");
  assert.equal(badgeState(r), "failed");
});

test("evidence with status != passed → failed", () => {
  for (const status of ["requested", "queued", "in_progress", "failed", "expired", "revoked"]) {
    const r = reconcileBadge(goodListing, { ...goodEvidence, status }, NOW);
    assert.equal(badgeState(r), "failed", `status ${status} must not verify`);
  }
});

test("passed but missing each required evidence field → failed", () => {
  for (const field of ["assigned_to_name_snapshot", "performed_at", "expires_at"]) {
    const r = reconcileBadge(goodListing, { ...goodEvidence, [field]: null }, NOW);
    assert.equal(r.issue, "mismatch", `${field} missing must downgrade`);
    assert.equal(badgeState(r), "failed");
  }
});

test("expired evidence → expired state", () => {
  const r = reconcileBadge(goodListing, { ...goodEvidence, expires_at: "2026-12-04T00:00:00Z" }, NOW);
  assert.equal(r.issue, "expired");
  assert.equal(badgeState(r), "expired");
});

test("expiry exactly now is expired (strictly greater wins)", () => {
  const r = reconcileBadge(goodListing, { ...goodEvidence, expires_at: NOW.toISOString() }, NOW);
  assert.equal(r.issue, "expired");
});

test("unparseable expiry → expired, never verified", () => {
  const r = reconcileBadge(goodListing, { ...goodEvidence, expires_at: "not-a-date" }, NOW);
  assert.equal(r.issue, "expired");
});

test("null listing or listing object without token fields → safe downgrade", () => {
  assert.equal(reconcileBadge(null, goodEvidence, NOW).issue, "no_evidence");
  // A listing that merely carries badge dates but no reference must not verify.
  const r = reconcileBadge({ verified_at: "2026-12-03T09:00:00Z", verification_expires_at: "2027-03-03T09:00:00Z" }, goodEvidence, NOW);
  assert.equal(r.issue, "no_evidence");
});

test("formatEtb: Amharic suffix, English prefix, thousands grouped", () => {
  assert.equal(formatEtb(12000, "am"), "12,000 ብር");
  assert.equal(formatEtb(12000, "en"), "ETB 12,000");
  assert.equal(formatEtb(12000), "12,000 ብር", "am is the default locale");
});
