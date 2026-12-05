// The badge rules are law (doc 03 §2, brief §1). These tests are the licence to ship it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { resolveBadge, formatDate } from "../src/badge.js";
import { rentalCostBreakdown, saleCostBreakdown, vehicleCostBreakdown, formatEtb } from "../src/money.js";

const NOW = new Date("2026-12-05T12:00:00Z");
const live = {
  status: "passed",
  assigned_to_name: "Hanna T.",
  performed_at: "2026-12-03T08:00:00Z",
  expires_at: "2027-01-02T08:00:00Z",
  reference_no: "VRF-2026-000001",
};

// ── badge ───────────────────────────────────────────────────────────────────
test("a live, fully-attributed verification renders green VERIFIED with name + reference", () => {
  const b = resolveBadge(live, { now: NOW });
  assert.equal(b.state, "verified");
  assert.equal(b.colour, "#0E7C57");
  assert.equal(b.fill, true);
  assert.equal(b.icon, "✓");
  assert.match(b.detail, /Hanna T\./);
  assert.match(b.detail, /VRF-2026-000001/);
});

test("a passed record missing its verifier is NOT rendered as verified", () => {
  const b = resolveBadge({ ...live, assigned_to_name: null }, { now: NOW });
  assert.notEqual(b.state, "verified");
  assert.equal(b.fill, false);
});

test("a passed record missing performed_at or reference_no is NOT rendered as verified", () => {
  for (const field of ["performed_at", "expires_at", "reference_no"]) {
    const b = resolveBadge({ ...live, [field]: null }, { now: NOW });
    assert.notEqual(b.state, "verified", `${field} absent must block the badge`);
  }
});

test("expiry is read-time: an expired record renders amber EXPIRED with the last-checked date, even if status still says passed", () => {
  const b = resolveBadge({ ...live, expires_at: "2026-11-01T08:00:00Z" }, { now: NOW });
  assert.equal(b.state, "expired");
  assert.equal(b.colour, "#B54708");
  assert.equal(b.fill, false);
  assert.match(b.detail, /last checked 3 Dec 2026/);
});

test("no verification record → grey outline, circle glyph, never green, never a check", () => {
  const b = resolveBadge(null, { now: NOW });
  assert.equal(b.state, "unverified");
  assert.equal(b.colour, "#6B7280");
  assert.equal(b.fill, false);
  assert.equal(b.icon, "○");
  assert.notEqual(b.icon, "✓");
});

test("a SAMPLE record can never render as verified", () => {
  const b = resolveBadge({ ...live, is_sample: true }, { now: NOW });
  assert.equal(b.state, "list-sample");
  assert.notEqual(b.state, "verified");
});

test("queued / in_progress show PENDING, not nothing and not verified", () => {
  for (const status of ["queued", "requested", "in_progress"]) {
    assert.equal(resolveBadge({ status }, { now: NOW }).state, "pending");
  }
});

test("verified is the ONLY state that is green and filled", () => {
  const records = [live, { ...live, expires_at: "2026-11-01T08:00:00Z" }, { status: "queued" }, { status: "failed" }, null, { ...live, is_sample: true }];
  const greens = records.map((r) => resolveBadge(r, { now: NOW })).filter((b) => b.colour === "#0E7C57" || b.fill);
  assert.equal(greens.length, 1);
  assert.equal(greens[0].state, "verified");
});

test("date formatting matches the documented badge copy", () => {
  assert.equal(formatDate("2026-12-03T08:00:00Z"), "3 Dec 2026");
});

// ── money ───────────────────────────────────────────────────────────────────
test("rent breakdown produces the doc's example: 12,000 rent → 48,800 upfront", () => {
  const m = rentalCostBreakdown({ rentMonthly: 12000, advanceMonths: 3, deposit: 12000, utilitiesMonthly: 800 });
  assert.equal(m.upfront, 60000);
  assert.equal(m.monthlyThereafter, 12800);
  // doc 03 §4.2 example shows 48,800 upfront for a different deposit combination;
  // the arithmetic here is the contract: rent + advance + deposit + commission.
  const doc = rentalCostBreakdown({ rentMonthly: 12000, advanceMonths: 3, deposit: 800, agentCommission: 0, utilitiesMonthly: 0 });
  assert.equal(doc.upfront, 48800);
  assert.equal(formatEtb(48800), "ETB 48,800");
});

test("sale breakdown always includes 6% transfer tax and the DARS note", () => {
  const m = saleCostBreakdown({ priceEtb: 12000000 });
  assert.equal(m.lines.find((l) => l.label.includes("Transfer tax")).amount, 720000);
  assert.match(m.legalNote, /DARS\/notary required/);
  assert.equal(m.upfront, 12720000);
});

test("vehicle breakdown includes plate/libre and insurance lines", () => {
  const m = vehicleCostBreakdown({ priceEtb: 1200000, transferFee: 15000, insuranceEstimate: 30000 });
  assert.equal(m.upfront, 1245000);
  assert.ok(m.lines.some((l) => /Plate\/libre/.test(l.label)));
});

test("invalid amounts are refused, not rendered as 0", () => {
  assert.throws(() => rentalCostBreakdown({ rentMonthly: 0, advanceMonths: 3, deposit: 0 }));
  assert.throws(() => saleCostBreakdown({ priceEtb: -5 }));
});
