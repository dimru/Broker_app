// The phone's read model must reach the same verdicts as the web's.
//
// These cases are written from the shapes staging actually returns — Postgres
// numeric as a string, ISO timestamps with microseconds, a null notification_ref
// for a Tier B goods listing — because a parser that only works on pretty JSON is
// a parser that fails on the first real row.

import "package:test/test.dart";
import "package:wollonet_mobile/core/badge/badge_rule.dart";
import "package:wollonet_mobile/core/listing/listing_card.dart";

void main() {
  final now = DateTime.parse("2026-12-05T12:00:00Z").toUtc();

  Map<String, dynamic> verifiedRow({String ref = "VRF-2026-000003"}) => {
        "id": "b0000000-0000-4000-8000-000000000001",
        "vertical": "rental",
        "tier": "A",
        "title": "[FIXTURE] 3-bedroom flat, Alem Tena",
        "description": null,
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
        "verifier_id": null,
        "verification_ref": ref,
        "verification_expires_at": "2027-03-07 05:37:28.178713+00",
        "published_at": "2026-12-07 05:37:28.178713+00",
      };

  Evidence goodEvidence({String ref = "VRF-2026-000003"}) => Evidence(
        status: EvidenceStatus.passed,
        assignedToName: "Hanna Tesfaye",
        performedAt: DateTime.parse("2026-12-07T05:37:28Z").toUtc(),
        expiresAt: DateTime.parse("2027-03-07T05:37:28Z").toUtc(),
        referenceNo: ref,
      );

  group("a verified rental", () {
    test("parses to a card with a live badge", () {
      final card = parseListing(verifiedRow(), evidence: goodEvidence(), now: now);
      expect(card.badge, isNotNull);
      expect(card.state, BadgeState.verified);
      expect(card.badgeIssue, BadgeIssue.none);
      expect(card.priceEtb, 12000);
      expect(card.subCity, "Bole");
      expect(card.bedrooms, 3);
      expect(card.furnished, isFalse);
      expect(card.leaseYearsRemaining, 42);
    });

    test("carries the verifier's name and date, not just a flag", () {
      final card = parseListing(verifiedRow(), evidence: goodEvidence(), now: now);
      expect(card.badge!.assignedToName, "Hanna Tesfaye");
      expect(card.badge!.performedAt, isNotNull);
    });

    test("Postgres numeric-as-string becomes a double", () {
      final card = parseListing(verifiedRow(), evidence: goodEvidence(), now: now);
      expect(card.priceEtb, isA<double>());
      expect(card.priceEtb, 12000.0);
    });
  });

  group("allInCost", () {
    test("derives advance from months x rent and totals honestly", () {
      final card = parseListing(verifiedRow(), evidence: goodEvidence(), now: now);
      final allIn = card.allIn!;
      // 3 x 12,000 advance + 12,000 deposit + 800 utilities
      expect(allIn.advance, 36000);
      expect(allIn.total, 48800);
      expect(allIn.lines.length, 3);
    });

    test("returns null rather than inventing a total", () {
      final row = verifiedRow();
      row["attributes"] = {"bedrooms": 3, "furnished": false};
      final card = parseListing(row, evidence: goodEvidence(), now: now);
      expect(card.allIn, isNull);
    });

    test("a zero-advance listing still totals deposit + utilities", () {
      final row = verifiedRow();
      row["attributes"] = {"advance_months": 0, "deposit": 6500, "utilities_est": 400};
      final card = parseListing(row, evidence: goodEvidence(), now: now);
      expect(card.allIn!.advance, 0);
      expect(card.allIn!.total, 6900);
      expect(card.allIn!.lines.length, 2);
    });
  });

  group("evidence that disagrees with the listing", () {
    test("a reference mismatch downgrades to failed, never verified", () {
      final card = parseListing(
        verifiedRow(ref: "VRF-2026-000003"),
        evidence: goodEvidence(ref: "VRF-2026-999999"),
        now: now,
      );
      expect(card.badge, isNull);
      expect(card.badgeIssue, BadgeIssue.mismatch);
      expect(card.state, BadgeState.failed);
    });

    test("no evidence row at all is unverified", () {
      final card = parseListing(verifiedRow(), now: now);
      expect(card.badge, isNull);
      expect(card.badgeIssue, BadgeIssue.noEvidence);
      expect(card.state, BadgeState.unverified);
    });

    test("expired evidence is expired, its own state", () {
      final expired = Evidence(
        status: EvidenceStatus.passed,
        assignedToName: "Hanna Tesfaye",
        performedAt: DateTime.parse("2025-01-01T00:00:00Z").toUtc(),
        expiresAt: DateTime.parse("2026-01-01T00:00:00Z").toUtc(),
        referenceNo: "VRF-2026-000003",
      );
      final card = parseListing(verifiedRow(), evidence: expired, now: now);
      expect(card.badge, isNull);
      expect(card.badgeIssue, BadgeIssue.expired);
      expect(card.state, BadgeState.expired);
    });
  });

  group("a Tier B goods listing", () {
    final goodsRow = {
      "id": "b0000000-0000-4000-8000-000000000004",
      "vertical": "goods",
      "tier": "B",
      "title": "[FIXTURE] Samsung fridge, 320L",
      "description": null,
      "price_etb": "18000.00",
      "sub_city": "Kirkos",
      "lease_years_remaining": null,
      "attributes": {"condition": "used"},
      "verified_at": null,
      "verifier_id": null,
      "verification_ref": null,
      "verification_expires_at": null,
      "published_at": "2026-12-07 05:37:28.178713+00",
    };

    test("is unverified, and that is not an error", () {
      final card = parseListing(goodsRow, now: now);
      expect(card.badge, isNull);
      expect(card.state, BadgeState.unverified);
      expect(card.tier, Tier.b);
    });

    test("has no all-in line, because Tier B makes no all-in promise", () {
      expect(parseListing(goodsRow, now: now).allIn, isNull);
    });

    test("bedrooms and lease are null, not zero", () {
      final card = parseListing(goodsRow, now: now);
      expect(card.bedrooms, isNull);
      expect(card.leaseYearsRemaining, isNull);
    });
  });

  group("lenient parsing", () {
    test("garbage money is 0, not a crash", () {
      final row = verifiedRow();
      row["price_etb"] = "not a number";
      final card = parseListing(row, now: now);
      expect(card.priceEtb, 0);
    });

    test("an unknown vertical falls back to goods rather than throwing", () {
      final row = verifiedRow();
      row["vertical"] = "spaceship";
      expect(parseListing(row, now: now).vertical, Vertical.goods);
    });

    test("a tier other than A is B — never A by accident", () {
      final row = verifiedRow();
      row["tier"] = null;
      expect(parseListing(row, now: now).tier, Tier.b);
    });

    test("timestamps with microseconds parse", () {
      final card = parseListing(verifiedRow(), evidence: goodEvidence(), now: now);
      expect(card.badge!.expiresAt!.isAfter(now), isTrue);
    });
  });

  group("vertical labels", () {
    test("every vertical has a label and a unit", () {
      for (final v in Vertical.values) {
        final l = verticalLabels[v];
        expect(l, isNotNull, reason: "$v");
        expect(l!.am.isNotEmpty, isTrue);
        expect(l.unit.isNotEmpty, isTrue);
      }
    });

    test("a rental's unit is per month, a sale's is a total", () {
      expect(verticalLabels[Vertical.rental]!.unit, "በወር");
      expect(verticalLabels[Vertical.sale]!.unit, "ጠቅላላ");
    });
  });
}
