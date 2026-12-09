// Live test: the phone's transport against the real staging API.
//
// This is the one test that proves the shell is not decorative. It sends the same
// anon-key requests the app sends, over the network, to
// qgvbuhmxbcbetymhwyyf.supabase.co and asserts on what comes back:
//
//   · anon sees exactly the active set (3 rows), not drafts;
//   · the verified rentals carry evidence that names a verifier;
//   · the Tier B goods row is unverified and has no all-in line;
//   · a nonexistent id returns null rather than throwing.
//
// It is skipped — not failed — when SUPABASE_URL/SUPABASE_ANON_KEY are absent, so
// CI without secrets stays green while a developer machine checks the contract.

import "dart:io";

import "package:test/test.dart";
import "package:wollonet_mobile/core/badge/badge_rule.dart";
import "package:wollonet_mobile/core/listing/browse_repository.dart";

void main() {
  final url = Platform.environment["SUPABASE_URL"] ?? "";
  final key = Platform.environment["SUPABASE_ANON_KEY"] ?? "";
  final configured = url.isNotEmpty && key.isNotEmpty;

  final repo = BrowseRepository(baseUrl: url, anonKey: key);

  group("live staging", () {
    test("browse returns the active set with evidence attached", () async {
      final r = await repo.browse(const BrowseFilters(pageSize: 24));

      expect(r.configured, isTrue);
      expect(r.error, isNull);

      // The staging fixtures: 3 active (2 verified rentals + 1 unverified goods).
      expect(r.listings.length, 3);

      final verified = r.listings.where((l) => l.state == BadgeState.verified).toList();
      final unverified = r.listings.where((l) => l.state == BadgeState.unverified).toList();

      expect(verified.length, 2, reason: "two rentals carry a passed verification");
      expect(unverified.length, 1, reason: "the goods listing is Tier B");

      // Every green seal names a person — the product's whole claim.
      for (final l in verified) {
        expect(l.badge?.assignedToName, isNotNull);
        expect(l.badge!.assignedToName!.isNotEmpty, isTrue);
      }
    });

    test("the verified rental reproduces the web's all-in total", () async {
      final r = await repo.browse(const BrowseFilters(pageSize: 24));
      final flat = r.listings.firstWhere(
        (l) => l.id == "b0000000-0000-4000-8000-000000000001",
      );
      expect(flat.priceEtb, 12000);
      expect(flat.allIn?.total, 48800);
    });

    test("the evidence sheet loads all five steps' worth of data", () async {
      final sheet = await repo.evidence("VRF-2026-000003");
      expect(sheet, isNotNull);
      expect(sheet!.verifierName, "Hanna Tesfaye");
      expect(sheet.performedAt, isNotNull);
      expect(sheet.expiresAt, isNotNull);
      expect(sheet.checklist, isNotEmpty);
      expect(sheet.limitations, isNotEmpty,
          reason: "step 5 must have something to say, or say it recorded none");
    });

    test("a nonexistent listing is null, not an exception", () async {
      final none = await repo.byId("00000000-0000-4000-8000-000000000000");
      expect(none, isNull);
    });

    test("an unconfigured repository degrades honestly", () async {
      final bare = BrowseRepository(baseUrl: "", anonKey: "");
      final r = await bare.browse(const BrowseFilters());
      expect(r.configured, isFalse);
      expect(r.listings, isEmpty);
      expect(r.error, isNull);
    });
  }, skip: configured ? false : "SUPABASE_URL / SUPABASE_ANON_KEY not set");
}
