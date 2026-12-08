// The badge rule, in Dart — a faithful port of apps/web/src/lib/badge-core.mjs.
//
// WHY THIS FILE EXISTS AT ALL
//
// A user who sees a green seal on the phone and a grey one on the web, for the
// same listing, has found a trust bug — not a styling difference. The web rule
// lives in one place and is tested; this is the same rule, and it is tested
// against the SAME fixtures (test/fixtures.json is generated from the web suite).
// If the two ever disagree, one of the suites goes red.
//
// The rule: a listing earns a green seal only when a stored verification row
// exists, is `passed`, names its verifier, carries performed/expires dates, has a
// reference equal to the listing's, and is not expired. Anything else is a
// downgrade, and the downgrade reason is returned so the UI can be specific
// instead of just grey.
//
// No Flutter import: this must be testable with `dart test` on a machine that has
// no toolchain for a device, which is what CI runs.

/// The states a verification row can be in.
enum EvidenceStatus {
  requested,
  queued,
  inProgress,
  passed,
  failed,
  expired,
  revoked;

  /// Parses the database vocabulary (`in_progress`), which is snake_case.
  static EvidenceStatus? parse(String? raw) {
    switch (raw) {
      case 'requested':
        return EvidenceStatus.requested;
      case 'queued':
        return EvidenceStatus.queued;
      case 'in_progress':
        return EvidenceStatus.inProgress;
      case 'passed':
        return EvidenceStatus.passed;
      case 'failed':
        return EvidenceStatus.failed;
      case 'expired':
        return EvidenceStatus.expired;
      case 'revoked':
        return EvidenceStatus.revoked;
      default:
        return null;
    }
  }
}

/// Why a listing is NOT verified. Maps to the shared badge vocabulary in
/// packages/ui/src/badge.js exactly as the web does:
///   none → verified · no_evidence → unverified · mismatch → failed · expired → expired
enum BadgeIssue { none, noEvidence, mismatch, expired }

/// The badge vocabulary the design system renders. Identical strings on both
/// platforms, so a screenshot review compares like with like.
enum BadgeState {
  verified,
  expired,
  failed,
  unverified;

  /// Wire name, for logs and test fixtures.
  String get wire => switch (this) {
        BadgeState.verified => 'verified',
        BadgeState.expired => 'expired',
        BadgeState.failed => 'failed',
        BadgeState.unverified => 'unverified',
      };
}

/// A stored verification row. Nulls are meaningful: a row missing its verifier or
/// its dates is a data defect and must never render a seal.
class Evidence {
  const Evidence({
    required this.status,
    this.assignedToName,
    this.performedAt,
    this.expiresAt,
    this.referenceNo,
    this.type,
  });

  final EvidenceStatus? status;
  final String? assignedToName;
  final DateTime? performedAt;
  final DateTime? expiresAt;
  final String? referenceNo;
  final String? type;

  /// Lenient parsing: a field that cannot be read stays null, which the
  /// reconciliation below treats as a defect rather than as an excuse to pass.
  factory Evidence.fromJson(Map<String, dynamic> json) => Evidence(
        status: EvidenceStatus.parse(json['status'] as String?),
        assignedToName: json['assigned_to_name_snapshot'] as String?,
        performedAt: _parseDate(json['performed_at']),
        expiresAt: _parseDate(json['expires_at']),
        referenceNo: json['reference_no'] as String?,
        type: json['type'] as String?,
      );
}

/// The denormalised badge fields carried on the listing row.
class ListingBadgeFields {
  const ListingBadgeFields({
    this.verificationRef,
    this.verifiedAt,
    this.verificationExpiresAt,
  });

  final String? verificationRef;
  final DateTime? verifiedAt;
  final DateTime? verificationExpiresAt;

  factory ListingBadgeFields.fromJson(Map<String, dynamic> json) =>
      ListingBadgeFields(
        verificationRef: json['verification_ref'] as String?,
        verifiedAt: _parseDate(json['verified_at']),
        verificationExpiresAt: _parseDate(json['verification_expires_at']),
      );
}

class BadgeReconciliation {
  const BadgeReconciliation({required this.evidence, required this.issue});
  final Evidence? evidence;
  final BadgeIssue issue;
}

/// The rule. Keep this in lockstep with reconcileBadge() in badge-core.mjs.
BadgeReconciliation reconcileBadge(
  ListingBadgeFields? listing,
  Evidence? evidence, {
  required DateTime now,
}) {
  if (listing == null ||
      listing.verificationRef == null ||
      listing.verificationRef!.isEmpty) {
    return const BadgeReconciliation(
        evidence: null, issue: BadgeIssue.noEvidence);
  }
  if (evidence == null) {
    return const BadgeReconciliation(
        evidence: null, issue: BadgeIssue.noEvidence);
  }

  // The listing's denormalised reference and the evidence row must name the same
  // verification. A row pointing at a verification that isn't its own is exactly
  // how a forged badge would look, so it downgrades.
  if (evidence.referenceNo != listing.verificationRef) {
    return const BadgeReconciliation(
        evidence: null, issue: BadgeIssue.mismatch);
  }
  if (evidence.status != EvidenceStatus.passed) {
    return const BadgeReconciliation(
        evidence: null, issue: BadgeIssue.mismatch);
  }

  // Incomplete evidence is a data defect, not a badge.
  if (evidence.assignedToName == null ||
      evidence.assignedToName!.isEmpty ||
      evidence.performedAt == null ||
      evidence.expiresAt == null) {
    return const BadgeReconciliation(
        evidence: null, issue: BadgeIssue.mismatch);
  }

  if (!evidence.expiresAt!.isAfter(now)) {
    return const BadgeReconciliation(evidence: null, issue: BadgeIssue.expired);
  }

  return BadgeReconciliation(evidence: evidence, issue: BadgeIssue.none);
}

/// Map a reconciliation to the shared badge vocabulary (doc 03 §2).
BadgeState badgeState(BadgeReconciliation r) => switch (r.issue) {
      BadgeIssue.none => BadgeState.verified,
      BadgeIssue.expired => BadgeState.expired,
      BadgeIssue.mismatch => BadgeState.failed,
      BadgeIssue.noEvidence => BadgeState.unverified,
    };

DateTime? _parseDate(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toUtc();
}
