// The listing read model — a faithful port of apps/web/src/lib/listing.ts.
//
// The web's contract has three properties the phone must share or the two surfaces
// will disagree in front of a user:
//
//   1. A listing's badge is derived from a stored verification row, never from a
//      flag. badge_rule.dart already holds the rule; this file only feeds it.
//   2. allInCost() returns null rather than guessing. A rental that states no
//      advance and no deposit has no honest total, and a confident "± All-in 0"
//      is worse than silence.
//   3. Nothing here throws on a malformed row. A field that cannot be read stays
//      null, which propagates as "unverified" or "no all-in" — never as a pass.
//
// Parsing is lenient in exactly the same places as the web: Postgres returns
// numeric columns as strings ("12000.00"), so every money field goes through num().

import "../badge/badge_rule.dart";

enum Vertical { rental, sale, vehicle, goods }

enum Tier { a, b }

Vertical? parseVertical(String? raw) => switch (raw) {
      "rental" => Vertical.rental,
      "sale" => Vertical.sale,
      "vehicle" => Vertical.vehicle,
      "goods" => Vertical.goods,
      _ => null,
    };

Tier parseTier(String? raw) => raw == "A" ? Tier.a : Tier.b;

extension TierWire on Tier {
  String get wire => this == Tier.a ? "A" : "B";
}

extension VerticalWire on Vertical {
  String get wire => switch (this) {
        Vertical.rental => "rental",
        Vertical.sale => "sale",
        Vertical.vehicle => "vehicle",
        Vertical.goods => "goods",
      };
}

/// The label the UI shows. Mirrors VERTICAL_LABELS in listing.ts, including the
/// unit that follows a price.
class VerticalLabel {
  const VerticalLabel(this.am, this.en, this.unit);
  final String am;
  final String en;

  /// The suffix that follows a price: rent is per month, everything else is a
  /// total. Getting this wrong misstates the terms of the listing.
  final String unit;
}

const Map<Vertical, VerticalLabel> verticalLabels = {
  Vertical.rental: VerticalLabel("ኪራይ", "Rentals", "በወር"),
  Vertical.sale: VerticalLabel("ሽያጭ", "For sale", "ጠቅላላ"),
  Vertical.vehicle: VerticalLabel("ተሽከርካሪ", "Vehicles", "ጠቅላላ"),
  Vertical.goods: VerticalLabel("ዕቃዎች", "Goods", "ጠቅላላ"),
};

/// Sub-cities we seed with — NOT the launch list (doc 02 §12.4).
const List<String> fixtureSubCities = ["Bole", "Yeka", "Kirkos"];

double? num_(Object? v) {
  if (v == null) return null;
  final n = v is num ? v.toDouble() : double.tryParse(v.toString());
  return (n == null || n.isNaN || n.isInfinite) ? null : n;
}

int? int_(Object? v) {
  final n = num_(v);
  return n == null ? null : n.round();
}

/// One row of the upfront cost breakdown (doc 03 R2, "show-the-money block").
class CostLine {
  const CostLine(this.label, this.amount);
  final String label;
  final double amount;
}

class AllInCost {
  const AllInCost({
    required this.advance,
    required this.deposit,
    required this.utilities,
    required this.total,
    required this.lines,
  });

  final double advance;
  final double deposit;
  final double utilities;
  final double total;
  final List<CostLine> lines;
}

/// The card model the browse list and the detail page both render.
class ListingCardModel {
  const ListingCardModel({
    required this.id,
    required this.vertical,
    required this.tier,
    required this.title,
    required this.priceEtb,
    required this.subCity,
    required this.badge,
    required this.badgeIssue,
    required this.allIn,
    required this.bedrooms,
    required this.furnished,
    required this.leaseYearsRemaining,
    required this.description,
  });

  final String id;
  final Vertical vertical;
  final Tier tier;
  final String title;
  final double priceEtb;
  final String subCity;

  /// Non-null only when the listing's denormalised fields and the stored
  /// evidence agree. The badge widget cannot be constructed any other way.
  final Evidence? badge;
  final BadgeIssue badgeIssue;
  final AllInCost? allIn;
  final int? bedrooms;
  final bool? furnished;
  final int? leaseYearsRemaining;
  final String? description;

  /// The vocabulary the badge widget renders. Named `state` rather than
  /// `badgeState`, which would shadow the function it calls and recurse.
  BadgeState get state =>
      badgeState(BadgeReconciliation(evidence: badge, issue: badgeIssue));
}

/// Build the upfront total from what the listing actually stores.
///
/// Same rule as the web: no components → null. The advance is derived (months ×
/// rent), the deposit and utilities are stated figures.
AllInCost? allInCost(Map<String, dynamic>? attributes, double priceEtb) {
  final a = attributes ?? const <String, dynamic>{};
  final advanceMonths = num_(a["advance_months"]);
  final deposit = num_(a["deposit"]);
  final utilities = num_(a["utilities_est"]);

  final lines = <CostLine>[];
  var advance = 0.0;

  if (advanceMonths != null && advanceMonths > 0) {
    advance = advanceMonths * priceEtb;
    lines.add(CostLine("${advanceMonths.toInt()} months advance", advance));
  }
  if (deposit != null && deposit > 0) lines.add(CostLine("Deposit", deposit));
  if (utilities != null && utilities > 0) {
    lines.add(CostLine("First month utilities", utilities));
  }

  if (lines.isEmpty) return null;
  final total = lines.fold<double>(0, (s, l) => s + l.amount);
  return AllInCost(
    advance: advance,
    deposit: deposit ?? 0,
    utilities: utilities ?? 0,
    total: total,
    lines: lines,
  );
}

/// Parse one listing row plus (optionally) its evidence row into a card.
///
/// [evidence] is passed separately because the web loads evidence in one batched
/// query keyed on reference_no rather than N+1; the phone keeps that shape.
ListingCardModel parseListing(
  Map<String, dynamic> row, {
  Evidence? evidence,
  DateTime? now,
}) {
  final price = num_(row["price_etb"]) ?? 0;
  final attributes = row["attributes"] is Map
      ? Map<String, dynamic>.from(row["attributes"] as Map)
      : null;

  final listingFields = ListingBadgeFields(
    verificationRef: row["verification_ref"] as String?,
    verifiedAt: _date(row["verified_at"]),
    verificationExpiresAt: _date(row["verification_expires_at"]),
  );

  // The evidence is passed through even when its reference disagrees with the
  // listing's: reconcileBadge is the thing that compares them, and it downgrades
  // a mismatch to BadgeIssue.mismatch. Pre-filtering to null here would collapse
  // "the evidence belongs to a different verification" into "there is no
  // evidence" — both unverified, but only one of them tells the truth.
  final r = reconcileBadge(
    listingFields,
    evidence,
    now: now ?? DateTime.now().toUtc(),
  );

  return ListingCardModel(
    id: row["id"] as String,
    vertical: parseVertical(row["vertical"] as String?) ?? Vertical.goods,
    tier: parseTier(row["tier"] as String?),
    title: (row["title"] as String?) ?? "",
    priceEtb: price,
    subCity: (row["sub_city"] as String?) ?? "",
    badge: r.evidence,
    badgeIssue: r.issue,
    allIn: allInCost(attributes, price),
    bedrooms: int_(attributes?["bedrooms"]),
    furnished: attributes?["furnished"] is bool
        ? attributes!["furnished"] as bool
        : null,
    leaseYearsRemaining: int_(row["lease_years_remaining"]),
    description: row["description"] as String?,
  );
}

DateTime? _date(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toUtc();
}
