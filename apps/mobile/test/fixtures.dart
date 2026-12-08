// The same eleven cases as apps/web/tests/badge.test.mjs, run against the Dart
// rule. This is the whole point of the port: the phone and the web must never
// disagree about whether a seal is green.
//
// The fixtures are duplicated here deliberately rather than generated, because a
// generated fixture hides the case names — and the case NAMES are the contract.
// If the web suite gains a case, this file must gain it too, or review fails.

import 'package:wollonet_mobile/core/badge/badge_rule.dart';


// Mirrors NOW in the web suite.
const String nowIso = '2026-12-05T12:00:00Z';

final DateTime now = DateTime.parse(nowIso).toUtc();

EvidenceStatus? statusOf(Object? status) => status is String ? EvidenceStatus.parse(status) : null;

Evidence evidence({
  Object? status = 'passed',
  Object? assignedToName = 'Hanna T.',
  Object? performedAt = '2026-12-03T09:00:00Z',
  // 2027, matching the web fixture. A 2026 date here silently expired the
  // 'good' case and turned the whole suite into a false negative.
  Object? expiresAt = '2027-03-03T09:00:00Z',
  Object? referenceNo = 'VRF-2026-000123',
}) =>
    Evidence(
      status: statusOf(status),
      assignedToName: assignedToName as String?,
      performedAt: performedAt is String ? DateTime.tryParse(performedAt)?.toUtc() : null,
      expiresAt: expiresAt is String ? DateTime.tryParse(expiresAt)?.toUtc() : null,
      referenceNo: referenceNo as String?,
    );

final ListingBadgeFields goodListing = ListingBadgeFields(
  verificationRef: 'VRF-2026-000123',
  verifiedAt: DateTime.parse('2026-12-03T09:00:00Z').toUtc(),
  verificationExpiresAt: DateTime.parse('2027-03-03T09:00:00Z').toUtc(),
);
