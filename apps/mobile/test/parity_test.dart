// Cross-platform parity: the phone and the web must never disagree about a seal.
//
// badge_rule_test.dart already pins the eleven shared badge cases. This file pins
// the *pipeline*: a full listing row plus its evidence row, run through the
// phone's parser, must produce the same badge state, issue, price and all-in total
// that the web's /browse would show for the same rows.
//
// The rows below are transcribed from staging's actual output (project
// qgvbuhmxbcbetymhwyyf, listing b0000000-…-0001/0002/0004) — numeric as string,
// microseconds in timestamps, a null verification_ref on the Tier B goods row —
// so a divergence here is a divergence a user would see.

import "package:test/test.dart";
import "package:wollonet_mobile/core/badge/badge_rule.dart";
import "package:wollonet_mobile/core/listing/listing_card.dart";

void main() {
  // The web suite's NOW, so both platforms judge expiry at the same instant.
  final now = DateTime.parse("2026-12-05T12:00:00Z").toUtc();

  group("staging row b…0001 (Tier A rental, verified)", () {
    final row = {
      "id": "b0000000-0000-4000-8000-000000000001",
      "vertical": "rental",
      "tier": "A",
      "title": "[FIXTURE] 3-bedroom flat, Alem Tena",
      "price_etb": "12000.00",
      "sub_city": "Bole",
      "lease_years_remaining": 42,
      "attributes": {
        "deposit": 12000,
        "bedrooms": 3,
        "furnished": false,
        "utilities_est": 800,
        "advance_months": 3,
      },
      "verified_at": "2026-12-07 05:37:28.178713+00",
      "verification_ref": "VRF-2026-000003",
      "verification_expires_at": "2027-03-07 05:37:28.178713+00",
    };
    final evidence = Evidence(
      status: EvidenceStatus.passed,
      assignedToName: "Hanna Tesfaye",
      performedAt: DateTime.parse("2026-12-07T05:37:28.178713Z").toUtc(),
      expiresAt: DateTime.parse("2027-03-07T05:37:28.178713Z").toUtc(),
      referenceNo: "VRF-2026-000003",
    );

    test("the seal is green and names its verifier", () {
      final card = parseListing(row, evidence: evidence, now: now);
      expect(card.state, BadgeState.verified);
      expect(card.badge?.assignedToName, "Hanna Tesfaye");
    });

    test("the all-in figure the web shows is reproduced exactly", () {
      // Web: 12,000 rent x 3 advance = 36,000 + 12,000 deposit + 800 utilities.
      final card = parseListing(row, evidence: evidence, now: now);
      expect(card.allIn?.total, 48800);
      expect(card.allIn?.lines.map((l) => l.amount).toList(), [36000, 12000, 800]);
    });

    test("the lease years the card shows match the row", () {
      expect(parseListing(row, evidence: evidence, now: now).leaseYearsRemaining, 42);
    });
  });

  group("staging row b…0004 (Tier B goods, unverified)", () {
    final row = {
      "id": "b0000000-0000-4000-8000-000000000004",
      "vertical": "goods",
      "tier": "B",
      "title": "[FIXTURE] Samsung fridge, 320L",
      "price_etb": "18000.00",
      "sub_city": "Kirkos",
      "lease_years_remaining": null,
      "attributes": {"condition": "used"},
      "verified_at": null,
      "verification_ref": null,
      "verification_expires_at": null,
    };

    test("no seal, and the label is the unverified one", () {
      final card = parseListing(row, now: now);
      expect(card.state, BadgeState.unverified);
      expect(card.badgeIssue, BadgeIssue.noEvidence);
      expect(card.tier, Tier.b);
    });

    test("no all-in line, because there is no promise to total", () {
      expect(parseListing(row, now: now).allIn, isNull);
    });
  });

  group("agreement with the shared badge vocabulary", () {
    // The four wire names the design system renders (doc 03 §2). If this list ever
    // changes on one platform, the other suite must change with it.
    test("every state maps to the doc's wire name", () {
      expect(BadgeState.verified.wire, "verified");
      expect(BadgeState.unverified.wire, "unverified");
      expect(BadgeState.expired.wire, "expired");
      expect(BadgeState.failed.wire, "failed");
    });

    test("all four states are reachable from a real row shape", () {
      final verified = parseListing({
        "id": "x",
        "vertical": "rental",
        "tier": "A",
        "title": "t",
        "price_etb": "1",
        "sub_city": "Bole",
        "verification_ref": "R1",
        "verified_at": "2026-12-01T00:00:00Z",
        "verification_expires_at": "2027-01-01T00:00:00Z",
      }, evidence: Evidence(
        status: EvidenceStatus.passed,
        assignedToName: "A",
        performedAt: DateTime.parse("2026-12-01T00:00:00Z"),
        expiresAt: DateTime.parse("2027-01-01T00:00:00Z"),
        referenceNo: "R1",
      ), now: now);
      expect(verified.state, BadgeState.verified);

      final unverified = parseListing({
        "id": "x",
        "vertical": "goods",
        "tier": "B",
        "title": "t",
        "price_etb": "1",
        "sub_city": "Bole",
      }, now: now);
      expect(unverified.state, BadgeState.unverified);

      final expired = parseListing({
        "id": "x",
        "vertical": "rental",
        "tier": "A",
        "title": "t",
        "price_etb": "1",
        "sub_city": "Bole",
        "verification_ref": "R2",
        "verified_at": "2025-01-01T00:00:00Z",
        "verification_expires_at": "2025-06-01T00:00:00Z",
      }, evidence: Evidence(
        status: EvidenceStatus.passed,
        assignedToName: "A",
        performedAt: DateTime.parse("2025-01-01T00:00:00Z"),
        expiresAt: DateTime.parse("2025-06-01T00:00:00Z"),
        referenceNo: "R2",
      ), now: now);
      expect(expired.state, BadgeState.expired);

      final failed = parseListing({
        "id": "x",
        "vertical": "rental",
        "tier": "A",
        "title": "t",
        "price_etb": "1",
        "sub_city": "Bole",
        "verification_ref": "R3",
        "verified_at": "2026-12-01T00:00:00Z",
        "verification_expires_at": "2027-01-01T00:00:00Z",
      }, evidence: Evidence(
        status: EvidenceStatus.passed,
        assignedToName: "A",
        performedAt: DateTime.parse("2026-12-01T00:00:00Z"),
        expiresAt: DateTime.parse("2027-01-01T00:00:00Z"),
        referenceNo: "DIFFERENT",
      ), now: now);
      expect(failed.state, BadgeState.failed);
    });
  });
}
