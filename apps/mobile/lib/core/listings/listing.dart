// A listing as the phone sees it.
//
// This mirrors the columns apps/web selects for a browse card, and it deliberately
// carries BOTH the denormalised badge fields on the listing and the joined
// evidence row. reconcileBadge() needs both: a listing that merely *says* it is
// verified, with no passed evidence naming the same reference, is unverified. The
// model must not be able to "helpfully" fill that gap in.

import '../badge/badge_rule.dart';

/// The verticals the database allows (d001_vertical_tier). Tier is NOT here,
/// because tier is a property of the vertical — see [Listing.tier].
enum Vertical {
  rental,
  sale,
  vehicle,
  goods;

  static Vertical? parse(String? raw) => switch (raw) {
        'rental' => Vertical.rental,
        'sale' => Vertical.sale,
        'vehicle' => Vertical.vehicle,
        'goods' => Vertical.goods,
        _ => null,
      };

  /// Amharic label, as the web's vertical tabs read.
  String get labelAm => switch (this) {
        Vertical.rental => 'ኪራይ',
        Vertical.sale => 'ሽያጭ',
        Vertical.vehicle => 'ተሽከርካሪ',
        Vertical.goods => 'ዕቃዎች',
      };
}

class Listing {
  const Listing({
    required this.id,
    required this.title,
    required this.priceEtb,
    required this.subCity,
    required this.vertical,
    required this.tier,
    required this.attributes,
    required this.badgeFields,
    required this.evidence,
  });

  final String id;
  final String title;
  final num priceEtb;
  final String subCity;

  /// Null when the database carries a vertical this build does not know. The UI
  /// shows it rather than guessing, so a new vertical is a visible gap and not a
  /// silent miscategorisation.
  final Vertical? vertical;

  /// 'A' or 'B'. Tier A is the verified tier: a rental/sale that must be checked
  /// before it can publish. Tier B publishes unverified and wears the label.
  final String tier;

  final Map<String, dynamic> attributes;

  final ListingBadgeFields badgeFields;
  final Evidence? evidence;

  bool get isTierA => tier == 'A';

  /// Bedrooms, when the vertical is a rental and the attribute is present.
  int? get bedrooms {
    final raw = attributes['bedrooms'];
    return raw is num ? raw.toInt() : null;
  }

  /// The all-in upfront figure the Tier A card may show: deposit plus the
  /// mandated advance. Absent attributes mean no figure — never an estimate.
  num? get allInUpfront {
    final deposit = attributes['deposit'];
    final advanceMonths = attributes['advance_months'];
    if (deposit is! num || advanceMonths is! num) return null;
    return deposit + priceEtb * advanceMonths;
  }

  factory Listing.fromJson(Map<String, dynamic> json) {
    final rawEvidence = json['evidence'];
    return Listing(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      // Supabase returns numeric columns as strings to avoid float drift.
      priceEtb: _num(json['price_etb']) ?? 0,
      subCity: json['sub_city'] as String? ?? '',
      vertical: Vertical.parse(json['vertical'] as String?),
      tier: json['tier'] as String? ?? 'B',
      attributes: (json['attributes'] as Map?)?.cast<String, dynamic>() ?? const {},
      badgeFields: ListingBadgeFields.fromJson(json),
      evidence: rawEvidence is Map
          ? Evidence.fromJson(rawEvidence.cast<String, dynamic>())
          : null,
    );
  }
}

num? _num(Object? raw) {
  if (raw is num) return raw;
  if (raw is String) return num.tryParse(raw);
  return null;
}
