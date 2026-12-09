// Reading listings from Supabase over plain REST — the same endpoints the web
// queries, with the same explicit column lists.
//
// Why REST through http and not supabase_flutter: the phone must be anon, and it
// must fail the same way the web fails. Both send the publishable key, both run
// under RLS as `anon`, and both return an empty *configured* result rather than
// inventing rows when the network is down. A shared query shape means a bug in
// one is a bug in the other, which is the point.
//
// Every failure mode returns a [BrowseResult] with a sentence the UI can show.
// Nothing here throws into a widget: a phone in a dead zone is the normal case
// this app was designed around, not an exception.

import "dart:async";
import "dart:convert";

import "package:http/http.dart" as http;

import "../badge/badge_rule.dart";
import "listing_card.dart";

/// Column list, explicit for the same reason as the web: a PII column added to
/// `listings` later must not leak through browse by accident.
final String listingColumns = [
  "id",
  "vertical",
  "tier",
  "title",
  "description",
  "price_etb",
  "sub_city",
  "lease_years_remaining",
  "attributes",
  "verified_at",
  "verifier_id",
  "verification_ref",
  "verification_expires_at",
  "published_at",
].join(",");

final String evidenceColumns = [
  "status",
  "assigned_to_name_snapshot",
  "performed_at",
  "expires_at",
  "reference_no",
  "type",
].join(",");

class BrowseFilters {
  const BrowseFilters({
    this.vertical,
    this.subCity,
    this.maxPriceEtb,
    this.minLeaseYears,
    this.sort,
    this.pageSize = 24,
  });

  final Vertical? vertical;
  final String? subCity;
  final double? maxPriceEtb;
  final int? minLeaseYears;

  /// "" newest · price_asc · price_desc · verified
  final String? sort;
  final int pageSize;
}

class BrowseResult {
  const BrowseResult({
    required this.listings,
    required this.total,
    required this.configured,
    this.error,
    this.offline = false,
  });

  final List<ListingCardModel> listings;
  final int? total;

  /// False when the build carries no Supabase config — an honest empty state,
  /// not a crash and not placeholder listings.
  final bool configured;
  final String? error;

  /// True when the failure was the network (no signal), which the UI treats as
  /// expected and recoverable rather than as an error.
  final bool offline;

  static const BrowseResult unconfigured =
      BrowseResult(listings: [], total: null, configured: false);
}

class BrowseRepository {
  BrowseRepository({
    required this.baseUrl,
    required this.anonKey,
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  /// e.g. https://qgvbuhmxbcbetymhwyyf.supabase.co — empty disables the repository.
  final String baseUrl;
  final String anonKey;
  final Duration timeout;
  final http.Client _client;

  bool get isConfigured => baseUrl.isNotEmpty && anonKey.isNotEmpty;

  Map<String, String> get _headers => {
        "apikey": anonKey,
        "Authorization": "Bearer $anonKey",
        "Accept": "application/json",
        "x-application-name": "wollonet-mobile",
      };

  /// Public browse. RLS already restricts to status='active'; the explicit filter
  /// is belt-and-braces so a future policy change cannot expose drafts here.
  Future<BrowseResult> browse(BrowseFilters f) async {
    if (!isConfigured) return BrowseResult.unconfigured;

    final params = <String, String>{
      "select": listingColumns,
      "status": "eq.active",
      "limit": "${f.pageSize}",
      ..._orderFor(f.sort),
    };
    if (f.vertical != null) params["vertical"] = "eq.${f.vertical!.wire}";
    if (f.subCity != null && f.subCity!.isNotEmpty)
      params["sub_city"] = "eq.${f.subCity}";
    if (f.maxPriceEtb != null)
      params["price_etb"] = "lte.${f.maxPriceEtb!.round()}";
    if (f.minLeaseYears != null) {
      params["lease_years_remaining"] = "gte.${f.minLeaseYears}";
    }

    final uri =
        Uri.parse("$baseUrl/rest/v1/listings").replace(queryParameters: params);

    final http.Response res;
    try {
      res = await _client.get(uri, headers: _headers).timeout(timeout);
    } on TimeoutException {
      return const BrowseResult(
        listings: [],
        total: null,
        configured: true,
        offline: true,
        error: "The connection timed out. Nothing was lost — pull to retry.",
      );
    } on http.ClientException catch (e) {
      return BrowseResult(
        listings: const [],
        total: null,
        configured: true,
        offline: true,
        error: "No connection: ${e.message}",
      );
    }

    if (res.statusCode != 200) {
      return BrowseResult(
        listings: const [],
        total: null,
        configured: true,
        error: "Query failed (${res.statusCode}): ${_shortBody(res.body)}",
      );
    }

    final decoded = jsonDecode(res.body);
    if (decoded is! List) {
      return const BrowseResult(
        listings: [],
        total: null,
        configured: true,
        error: "The server returned an unexpected shape.",
      );
    }

    final rows = decoded.whereType<Map<String, dynamic>>().toList();
    final cards = await attachBadges(rows);
    return BrowseResult(listings: cards, total: cards.length, configured: true);
  }

  /// One listing by id, active only. Returns null for "not found" — the detail
  /// screen shows an honest empty state rather than an error.
  Future<ListingCardModel?> byId(String id) async {
    if (!isConfigured) return null;
    final uri =
        Uri.parse("$baseUrl/rest/v1/listings").replace(queryParameters: {
      "select": listingColumns,
      "id": "eq.$id",
      "status": "eq.active",
      "limit": "1",
    });
    try {
      final res = await _client.get(uri, headers: {
        ..._headers,
        "Accept": "application/vnd.pgrst.object+json"
      }).timeout(timeout);
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return null;
      final cards = await attachBadges([decoded]);
      return cards.isEmpty ? null : cards.first;
    } on Exception {
      return null;
    }
  }

  /// The full verification row behind a badge (evidence sheet, doc 03 §4).
  Future<EvidenceSheet?> evidence(String referenceNo) async {
    if (!isConfigured) return null;
    final uri =
        Uri.parse("$baseUrl/rest/v1/verifications").replace(queryParameters: {
      "select": [
        ...evidenceColumns.split(","),
        "checklist",
        "limitations",
        "report_url",
        "cost_etb",
        "subject_type",
        "subject_id",
      ].join(","),
      "reference_no": "eq.$referenceNo",
      "status": "eq.passed",
      "limit": "1",
    });
    try {
      final res = await _client.get(uri, headers: _headers).timeout(timeout);
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! List || decoded.isEmpty) return null;
      final row = decoded.first as Map<String, dynamic>;
      return EvidenceSheet.fromJson(row);
    } on Exception {
      return null;
    }
  }

  /// One extra query per page keyed on reference_no (unique, indexed), not N+1.
  Future<List<ListingCardModel>> attachBadges(
      List<Map<String, dynamic>> rows) async {
    final refs = rows
        .map((r) => r["verification_ref"] as String?)
        .whereType<String>()
        .toSet();
    final byRef = <String, Evidence>{};

    if (refs.isNotEmpty) {
      final uri =
          Uri.parse("$baseUrl/rest/v1/verifications").replace(queryParameters: {
        "select": evidenceColumns,
        "reference_no": "in.(${refs.map(_quote).join(",")})",
      });
      try {
        final res = await _client.get(uri, headers: _headers).timeout(timeout);
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          if (decoded is List) {
            for (final raw in decoded.whereType<Map<String, dynamic>>()) {
              final ev = Evidence.fromJson(raw);
              final ref = ev.referenceNo;
              if (ref != null) byRef[ref] = ev;
            }
          }
        }
      } on Exception {
        // Evidence failing to load downgrades every card to unverified, which is
        // the safe direction: an absent seal, never a wrong one.
      }
    }

    final now = DateTime.now().toUtc();
    return rows
        .map((r) => parseListing(
              r,
              evidence: byRef[r["verification_ref"] as String?],
              now: now,
            ))
        .toList();
  }

  /// PostgREST `in.(a,b)` needs values that contain no commas or parentheses;
  /// reference numbers are `VRF-2026-000003`, but quote defensively anyway.
  String _quote(String v) => v.replaceAll(RegExp(r'[,()"]'), "");

  Map<String, String> _orderFor(String? sort) => switch (sort) {
        "price_asc" => {"order": "price_etb.asc"},
        "price_desc" => {"order": "price_etb.desc"},
        "verified" => {"order": "verified_at.desc.nullslast"},
        _ => {"order": "published_at.desc"},
      };

  String _shortBody(String body) =>
      body.length <= 160 ? body : "${body.substring(0, 160)}…";
}

/// A checklist finding inside the verification row.
class Finding {
  const Finding(this.item, this.result, this.note);
  final String item;

  /// "pass" | "fail" | "na"
  final String result;
  final String? note;

  static Finding? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final item = raw["item"];
    if (item is! String) return null;
    return Finding(
      item,
      (raw["result"] as String?) ?? "na",
      raw["note"] as String?,
    );
  }
}

/// The evidence sheet: the verification row behind a badge, in full.
class EvidenceSheet {
  const EvidenceSheet({
    required this.referenceNo,
    required this.verifierName,
    required this.performedAt,
    required this.expiresAt,
    required this.type,
    required this.checklist,
    required this.limitations,
    required this.reportUrl,
    required this.costEtb,
  });

  final String? referenceNo;
  final String? verifierName;
  final DateTime? performedAt;
  final DateTime? expiresAt;
  final String? type;
  final List<Finding> checklist;
  final List<String> limitations;
  final String? reportUrl;
  final double? costEtb;

  factory EvidenceSheet.fromJson(Map<String, dynamic> json) {
    final findings = (json["checklist"] is List)
        ? (json["checklist"] as List)
            .map(Finding.fromJson)
            .whereType<Finding>()
            .toList()
        : <Finding>[];
    final limits = (json["limitations"] is List)
        ? (json["limitations"] as List)
            .map((l) => l is Map ? l["limitation"] : null)
            .whereType<String>()
            .toList()
        : <String>[];
    return EvidenceSheet(
      referenceNo: json["reference_no"] as String?,
      verifierName: json["assigned_to_name_snapshot"] as String?,
      performedAt: _date(json["performed_at"]),
      expiresAt: _date(json["expires_at"]),
      type: json["type"] as String?,
      checklist: findings,
      limitations: limits,
      reportUrl: json["report_url"] as String?,
      costEtb: num_(json["cost_etb"]),
    );
  }

  static DateTime? _date(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }
}
