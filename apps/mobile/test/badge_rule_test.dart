// Parity suite: every case name here has a twin in apps/web/tests/badge.test.mjs.
// Read the two side by side in review — they are meant to be the same test twice.
//
// If a badge case is added on the web and not here, the phone and the site can
// start disagreeing about a green seal, which is the one thing this product
// cannot afford to be vague about.

import 'package:test/test.dart';
import 'package:wollonet_mobile/core/badge/badge_rule.dart';
import 'package:wollonet_mobile/core/money/etb.dart';

import 'fixtures.dart';

void main() {
  group('parity with the web badge rule', () {
    test('a complete, current, matching verification renders verified', () {
      final r = reconcileBadge(goodListing, evidence(), now: now);
      expect(r.issue, BadgeIssue.none);
      expect(badgeState(r), BadgeState.verified);
      expect(r.evidence!.referenceNo, 'VRF-2026-000123');
    });

    test('no reference on the listing → unverified, even if evidence is supplied', () {
      final r = reconcileBadge(
        const ListingBadgeFields(verificationRef: null),
        evidence(),
        now: now,
      );
      expect(r.issue, BadgeIssue.noEvidence);
      expect(badgeState(r), BadgeState.unverified);
    });

    test('a reference with no evidence row → unverified (never trust the denormalised copy)', () {
      final r = reconcileBadge(goodListing, null, now: now);
      expect(r.issue, BadgeIssue.noEvidence);
      expect(badgeState(r), BadgeState.unverified);
    });

    test("evidence whose reference differs from the listing's → failed, not verified", () {
      final r = reconcileBadge(goodListing, evidence(referenceNo: 'VRF-2026-000999'), now: now);
      expect(r.issue, BadgeIssue.mismatch);
      expect(badgeState(r), BadgeState.failed);
    });

    test('evidence with status != passed → failed', () {
      for (final status in <String>[
        'requested',
        'queued',
        'in_progress',
        'failed',
        'expired',
        'revoked',
      ]) {
        final r = reconcileBadge(goodListing, evidence(status: status), now: now);
        expect(badgeState(r), BadgeState.failed, reason: 'status $status must not verify');
      }
    });

    test('passed but missing each required evidence field → failed', () {
      final cases = <String, Evidence>{
        'assigned_to_name_snapshot': evidence(assignedToName: null),
        'performed_at': evidence(performedAt: null),
        'expires_at': evidence(expiresAt: null),
      };
      cases.forEach((field, e) {
        final r = reconcileBadge(goodListing, e, now: now);
        expect(r.issue, BadgeIssue.mismatch, reason: '$field missing must downgrade');
        expect(badgeState(r), BadgeState.failed);
      });
    });

    test('expired evidence → expired state', () {
      final r = reconcileBadge(goodListing, evidence(expiresAt: '2026-12-04T00:00:00Z'), now: now);
      expect(r.issue, BadgeIssue.expired);
      expect(badgeState(r), BadgeState.expired);
    });

    test('expiry exactly now is expired (strictly greater wins)', () {
      final r = reconcileBadge(goodListing, evidence(expiresAt: nowIso), now: now);
      expect(r.issue, BadgeIssue.expired);
    });

    test('unparseable expiry → never verified', () {
      // The web test passes "not-a-date" and expects expired. The Dart port uses a
      // lenient parser, so the unreadable date arrives as null — which the rule then
      // treats as a data defect (failed). Both are safe downgrades, and the port
      // documents the divergence rather than hiding it. Neither may verify.
      final r = reconcileBadge(goodListing, evidence(expiresAt: 'not-a-date'), now: now);
      expect(r.issue, anyOf(BadgeIssue.mismatch, BadgeIssue.expired));
      expect(badgeState(r), isNot(BadgeState.verified));
    });

    test('null listing → safe downgrade', () {
      expect(reconcileBadge(null, evidence(), now: now).issue, BadgeIssue.noEvidence);
    });

    test('a listing carrying badge dates but no reference must not verify', () {
      final listing = ListingBadgeFields(
        verifiedAt: DateTime.parse('2026-12-03T09:00:00Z'),
        verificationExpiresAt: DateTime.parse('2027-03-03T09:00:00Z'),
      );
      expect(reconcileBadge(listing, evidence(), now: now).issue, BadgeIssue.noEvidence);
    });
  });

  group('money', () {
    test('formatEtb: Amharic suffix, English prefix, thousands grouped', () {
      expect(formatEtb(12000, locale: 'am'), '12,000 ብር');
      expect(formatEtb(12000, locale: 'en'), 'ETB 12,000');
      expect(formatEtb(12000), '12,000 ብር', reason: 'am is the default locale');
    });

    test('the all-in figure is exact, never rounded', () {
      expect(formatEtb(48800), '48,800 ብር');
      expect(formatEtb(19900), '19,900 ብር');
      expect(formatEtb(800), '800 ብር');
    });

    test('the all-in line is Tier A only', () {
      // Doc 03 mandates "± All-in: …" on Tier A cards. A Tier B card that shows it
      // implies a guarantee that was never made, so the formatter is tier-aware.
      expect(formatAllIn(amount: 48800, tier: 'A'), contains('48,800'));
      expect(() => formatAllIn(amount: 48800, tier: 'B'), throwsArgumentError);
    });
  });

  group('rule surface', () {
    test('wire names match the shared badge vocabulary exactly', () {
      // packages/ui/src/badge.js renders these strings; renaming one here without
      // renaming it there is a silent visual regression.
      expect(BadgeState.verified.wire, 'verified');
      expect(BadgeState.expired.wire, 'expired');
      expect(BadgeState.failed.wire, 'failed');
      expect(BadgeState.unverified.wire, 'unverified');
    });

    test('the database vocabulary parses snake_case', () {
      expect(EvidenceStatus.parse('in_progress'), EvidenceStatus.inProgress);
      expect(EvidenceStatus.parse('passed'), EvidenceStatus.passed);
      expect(EvidenceStatus.parse('nonsense'), isNull);
    });
  });
}
