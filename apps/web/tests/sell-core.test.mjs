// Tests for the sell flow's validation rules.
//
// Each case is chosen to match a constraint that actually exists in the schema, so
// that if the database's rule changes and this module does not, a case here fails
// rather than the seller seeing a Postgres error code in production. The mapping is
// named in each test.

import { test } from "node:test";
import assert from "node:assert/strict";
import {
  EMPTY_DRAFT,
  LAUNCH_SUB_CITIES,
  formatBirr,
  nextStep,
  tierForVertical,
  validateDraft,
} from "../src/lib/sell-core.mjs";

/** @type {import("../src/lib/sell-core").DraftInput} */
const good = {
  vertical: "rental",
  title: "Two-bedroom, Bole",
  description: "Quiet compound, 24h water.",
  price: "12000",
  subCity: "Bole",
  leaseYearsRemaining: "45",
  bedrooms: "2",
  furnished: "yes",
};

test("D-001: rental and vehicle are Tier A; sale and goods are Tier B", () => {
  // d001_vertical_tier in 0002_core_types — anything else is rejected by the schema.
  assert.equal(tierForVertical("rental"), "A");
  assert.equal(tierForVertical("vehicle"), "A");
  assert.equal(tierForVertical("sale"), "B");
  assert.equal(tierForVertical("goods"), "B");
});

test("an empty draft reports every missing field at once, not the first", () => {
  const r = validateDraft(EMPTY_DRAFT);
  assert.equal(r.ok, false);
  assert.ok(r.ok === false);
  const fields = r.errors.map((e) => e.field);
  assert.deepEqual(fields.sort(), ["price", "subCity", "title", "vertical"]);
});

test("a complete rental produces the row shape listings_owner_insert expects", () => {
  const r = validateDraft(good);
  assert.ok(r.ok);
  assert.equal(r.listing.vertical, "rental");
  assert.equal(r.listing.tier, "A");
  assert.equal(r.listing.price_etb, 12000);
  assert.equal(r.listing.sub_city, "Bole");
  assert.equal(r.listing.lease_years_remaining, 45);
  assert.equal(r.listing.attributes.bedrooms, 2);
  assert.equal(r.listing.attributes.furnished, true);
  // The search_vector is generated from attributes->>'searchable'.
  assert.match(String(r.listing.attributes.searchable), /Two-bedroom/);
});

test("no badge field is ever produced by this module", () => {
  // verified_at, verifier_id, verification_ref and verification_expires_at are
  // written only inside issue_verification(). A draft that carried them would be
  // rejected by tier_b_never_verified or trg_live_verification; more importantly it
  // would mean the sell flow could mint its own badge.
  const r = validateDraft(good);
  assert.ok(r.ok);
  for (const k of ["verified_at", "verifier_id", "verification_ref", "verification_expires_at"]) {
    assert.equal(k in r.listing, false, `${k} must not be settable by the seller`);
  }
});

test("property_requires_lease_years: rental and sale must state lease years", () => {
  for (const vertical of ["rental", "sale"]) {
    const r = validateDraft({ ...good, vertical, leaseYearsRemaining: "" });
    assert.equal(r.ok, false);
    assert.ok(r.ok === false);
    assert.ok(r.errors.some((e) => e.field === "leaseYearsRemaining"));
  }
  // vehicle and goods must NOT be asked for it.
  const v = validateDraft({ ...good, vertical: "goods", leaseYearsRemaining: "" });
  assert.ok(v.ok);
  assert.equal(v.listing.lease_years_remaining, null);
});

test("lease years must be a whole number within the column's 0–99 range", () => {
  for (const bad of ["-1", "100", "4.5", "many"]) {
    const r = validateDraft({ ...good, leaseYearsRemaining: bad });
    assert.equal(r.ok, false, `"${bad}" should be refused`);
  }
  assert.ok(validateDraft({ ...good, leaseYearsRemaining: "0" }).ok, "0 is legal (lease ending)");
  assert.ok(validateDraft({ ...good, leaseYearsRemaining: "99" }).ok, "99 is the ceiling");
});

test("price: commas are a formatting nicety, not a number", () => {
  const r = validateDraft({ ...good, price: "12,000" });
  assert.ok(r.ok);
  assert.equal(r.listing.price_etb, 12000);
});

test("price: negative, non-numeric, over-precise and empty are all refused", () => {
  for (const bad of ["-5", "abc", "", "12.345"]) {
    const r = validateDraft({ ...good, price: bad });
    assert.equal(r.ok, false, `"${bad}" should be refused`);
    assert.ok(r.ok === false);
    assert.ok(r.errors.some((e) => e.field === "price"));
  }
});

test("price 0 is legal — price_etb check is >= 0", () => {
  // Some listings are genuinely free (a sublet swap, a disposal). The schema allows
  // it, so the UI must not invent a floor.
  const r = validateDraft({ ...good, price: "0" });
  assert.ok(r.ok);
  assert.equal(r.listing.price_etb, 0);
});

test("title: 1–140 characters, trimmed before measuring", () => {
  assert.equal(validateDraft({ ...good, title: "   " }).ok, false, "whitespace is not a title");
  assert.ok(validateDraft({ ...good, title: "x".repeat(140) }).ok);
  assert.equal(validateDraft({ ...good, title: "x".repeat(141) }).ok, false);
  const padded = validateDraft({ ...good, title: "  Bole flat  " });
  assert.ok(padded.ok);
  assert.equal(padded.listing.title, "Bole flat");
});

test("an empty description stores NULL, not an empty string", () => {
  const r = validateDraft({ ...good, description: "   " });
  assert.ok(r.ok);
  assert.equal(r.listing.description, null);
});

test("bedrooms are omitted when unstated — never defaulted to zero", () => {
  const r = validateDraft({ ...good, bedrooms: "" });
  assert.ok(r.ok);
  assert.equal("bedrooms" in r.listing.attributes, false);
});

test("furnished is only recorded for an explicit yes or no", () => {
  const unstated = validateDraft({ ...good, furnished: "" });
  assert.ok(unstated.ok);
  assert.equal("furnished" in unstated.listing.attributes, false);
  const yes = validateDraft({ ...good, furnished: "yes" });
  assert.ok(yes.ok);
  assert.equal(yes.listing.attributes.furnished, true);
  const no = validateDraft({ ...good, furnished: "no" });
  assert.ok(no.ok);
  assert.equal(no.listing.attributes.furnished, false);
});

test("sub-city is required and the launch set is the one doc 02 names", () => {
  assert.deepEqual([...LAUNCH_SUB_CITIES], ["Bole", "Yeka", "Nifas Silk-Lafto", "Kirkos"]);
  assert.equal(validateDraft({ ...good, subCity: "" }).ok, false);
});

test("nextStep never offers 'publish' for an unverified Tier A listing", () => {
  // publish_listing() refuses it with I-L3. Offering the button and then failing
  // would be the product telling the seller something untrue.
  assert.equal(nextStep("A", "draft").key, "request_verification");
  assert.equal(nextStep("A", "pending_verification").key, "waiting");
  assert.equal(nextStep("B", "draft").key, "publish");
  assert.equal(nextStep("A", "active").key, "done");
  assert.equal(nextStep("B", "active").key, "done");
});

test("money is formatted in birr, integer when whole", () => {
  assert.equal(formatBirr(12000), "12,000 ብር");
  assert.equal(formatBirr(6500), "6,500 ብር");
  assert.equal(formatBirr(12000.5), "12,000.50 ብር");
  // Must agree with the badge module and the mobile formatter.
  assert.equal(formatBirr(0), "0 ብር");
});
