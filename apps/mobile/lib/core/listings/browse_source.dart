// Where the browse screen's rows come from.
//
// Right now: the three listings that exist in staging, captured verbatim from the
// database on 2026-12-09 (docs/gate-4-mobile-shell.md records the query). This is
// deliberately a stub with a named seam, not a fake network client:
//
//   · the JSON is the real shape `/rest/v1/listings?select=...&status=eq.active`
//     returns, badge join included, so swapping in an HTTP call changes the
//     transport and nothing else;
//   · there is no client-side badge logic here — reconcileBadge() decides, exactly
//     as on the web;
//   · it cannot pretend to be more than it is: the browse screen says on screen
//     that it is showing saved rows, because an offline-first app that silently
//     serves stale data as live is the bug this product exists to avoid.
//
// The HTTP fetch is the next change; it needs the anon key, which is a deployment
// secret rather than something to hardcode here.

import '../badge/badge_rule.dart';
import 'listing.dart';

/// One row, in the exact shape PostgREST returns for the browse query.
const _snapshot = <Map<String, dynamic>>[
  {
    'id': 'b0000000-0000-4000-8000-000000000001',
    'title': '[FIXTURE] 3-bedroom flat, Alem Tena',
    'price_etb': '12000.00',
    'sub_city': 'Bole',
    'vertical': 'rental',
    'tier': 'A',
    'lease_years_remaining': 42,
    'attributes': {
      'deposit': 12000,
      'bedrooms': 3,
      'furnished': false,
      'utilities_est': 800,
      'advance_months': 3,
    },
    'verification_ref': 'VRF-2026-000003',
    'verified_at': '2026-12-07T05:37:28.178713Z',
    'verification_expires_at': '2027-03-07T05:37:28.178713Z',
    'evidence': {
      'status': 'passed',
      'assigned_to_name_snapshot': 'Hanna Tesfaye',
      'performed_at': '2026-12-07T05:37:28.178713Z',
      'expires_at': '2027-03-07T05:37:28.178713Z',
      'reference_no': 'VRF-2026-000003',
      'type': 'condition_report',
    },
  },
  {
    'id': 'b0000000-0000-4000-8000-000000000004',
    'title': '[FIXTURE] Samsung fridge, 320L',
    'price_etb': '18000.00',
    'sub_city': 'Kirkos',
    'vertical': 'goods',
    'tier': 'B',
    'lease_years_remaining': null,
    'attributes': {'condition': 'used'},
    'verification_ref': null,
    'verified_at': null,
    'verification_expires_at': null,
    'evidence': null,
  },
  {
    'id': 'b0000000-0000-4000-8000-000000000002',
    'title': '[FIXTURE] 1-bedroom, Yeka hills',
    'price_etb': '6500.00',
    'sub_city': 'Yeka',
    'vertical': 'rental',
    'tier': 'A',
    'lease_years_remaining': 8,
    'attributes': {
      'deposit': 6500,
      'bedrooms': 1,
      'furnished': true,
      'utilities_est': 400,
      'advance_months': 2,
    },
    'verification_ref': 'VRF-2026-000004',
    'verified_at': '2026-12-07T05:37:28.178713Z',
    'verification_expires_at': '2027-03-08T01:29:15.439394Z',
    'evidence': {
      'status': 'passed',
      'assigned_to_name_snapshot': 'Hanna Tesfaye',
      'performed_at': '2026-12-07T05:37:28.178713Z',
      'expires_at': '2027-03-08T01:29:15.439394Z',
      'reference_no': 'VRF-2026-000004',
      'type': 'condition_report',
    },
  },
];

/// What a browse row looks like after the badge rule has run over it. The state is
/// computed once, here, so no widget can disagree with the badge it draws.
class BrowseRow {
  const BrowseRow({required this.listing, required this.badge});

  final Listing listing;
  final BadgeState badge;

  bool get isVerified => badge == BadgeState.verified;
}

class BrowseSource {
  const BrowseSource({required this.rows, required this.capturedAt, required this.isSnapshot});

  final List<BrowseRow> rows;
  final DateTime capturedAt;

  /// True while these are the saved rows rather than a live fetch. The screen
  /// shows this; a build that quietly flipped it to false without an HTTP client
  /// would be lying to the buyer.
  final bool isSnapshot;

  /// Loads the rows and applies the badge rule to each.
  ///
  /// [now] is injectable so tests can fix the clock; the badge rule is
  /// time-dependent and an expired seal must go grey rather than stay green.
  static BrowseSource load({DateTime? now}) {
    final clock = now ?? DateTime.now().toUtc();
    final rows = _snapshot.map((json) {
      final listing = Listing.fromJson(json);
      final rec = reconcileBadge(listing.badgeFields, listing.evidence, now: clock);
      return BrowseRow(listing: listing, badge: badgeState(rec));
    }).toList()
      ..sort((a, b) => b.listing.priceEtb.compareTo(a.listing.priceEtb));

    return BrowseSource(
      rows: rows,
      capturedAt: DateTime.utc(2026, 12, 9),
      isSnapshot: true,
    );
  }
}
