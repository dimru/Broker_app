// Listing detail + the evidence sheet, in the doc's exact order (doc 03 §4):
//
//   1 what was checked · 2 who checked it · 3 when · 4 the document ·
//   5 WHAT WAS NOT CHECKED
//
// Step five is the most trust-building element in the product, and it is the one
// a phone UI is most tempted to collapse for space. It does not get collapsed
// here: if the sheet renders, all five steps render, and a missing limitation list
// says "no limitation list was recorded" rather than showing nothing.
//
// When a listing is not verified, the sheet is not shown at all — instead the
// screen says why (expired / mismatch / never verified) in the user's language.
// There is no placeholder sheet that looks like evidence.

import "package:flutter/material.dart";

import "../../core/badge/badge_rule.dart";
import "../../core/listing/browse_repository.dart";
import "../../core/listing/listing_card.dart";
import "../../core/money/etb.dart";
import "../../core/theme/tokens.dart";
import "../chrome.dart";
import "../theme.dart";
import "../verification_badge.dart";

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({
    super.key,
    required this.repository,
    required this.listing,
  });

  final BrowseRepository repository;
  final ListingCardModel listing;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  EvidenceSheet? _evidence;
  bool _loadingEvidence = false;
  bool _evidenceFailed = false;

  @override
  void initState() {
    super.initState();
    _loadEvidence();
  }

  Future<void> _loadEvidence() async {
    final ref = widget.listing.badge?.referenceNo;
    if (ref == null) return;
    setState(() => _loadingEvidence = true);
    final ev = await widget.repository.evidence(ref);
    if (!mounted) return;
    setState(() {
      _evidence = ev;
      _evidenceFailed = ev == null;
      _loadingEvidence = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final label = verticalLabels[l.vertical]!;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: WolloNetTokens.surface0,
        surfaceTintColor: WolloNetTokens.surface0,
        foregroundColor: WolloNetTokens.ink900,
        title: Text(
          label.am,
          style:
              bodyStyle(size: WolloNetTokens.bodySize, weight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: WolloNetTokens.space6),
        children: [
          Padding(
            padding: const EdgeInsets.all(WolloNetTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VerificationBadge(
                  badge: l.badge,
                  issue: l.badgeIssue,
                  onTap: l.badge != null ? () {} : null,
                ),
                const SizedBox(height: WolloNetTokens.space3),
                Text(
                  l.title,
                  style: bodyStyle(
                    size: WolloNetTokens.h1Size,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: WolloNetTokens.space2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      formatEtb(l.priceEtb),
                      style: latinStyle(
                        size: WolloNetTokens.displaySize,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label.unit,
                      style: bodyStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: WolloNetTokens.ink600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: WolloNetTokens.space2),
                Text(
                  [
                    l.subCity,
                    label.am,
                    if (l.bedrooms != null) "${l.bedrooms} መኝታ ቤት",
                    if (l.furnished == true) "የተገጠመ",
                    if (l.leaseYearsRemaining != null)
                      "${l.leaseYearsRemaining} ዓመት ሊዝ",
                  ].join(" · "),
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.ink600,
                  ),
                ),
              ],
            ),
          ),

          // Show-the-money block (doc 03 R2 / §4) — derived from stored
          // attributes, and absent when they do not add up to an honest total.
          if (l.allIn != null)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
              child: _MoneyBlock(cost: l.allIn!, price: l.priceEtb),
            ),

          if (l.description != null && l.description!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(WolloNetTokens.space4),
              child: Text(
                l.description!,
                style: bodyStyle(
                    size: WolloNetTokens.bodySize,
                    color: WolloNetTokens.ink900),
              ),
            ),

          const SizedBox(height: WolloNetTokens.space2),

          // The evidence sheet, or the honest reason there is none.
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
            child: Container(
              decoration: BoxDecoration(
                color: WolloNetTokens.surface0,
                border: Border.all(color: WolloNetTokens.border200),
                borderRadius: BorderRadius.circular(WolloNetTokens.radiusSheet),
              ),
              padding: const EdgeInsets.all(WolloNetTokens.space4),
              child: _EvidenceSection(
                listing: l,
                evidence: _evidence,
                loading: _loadingEvidence,
                failed: _evidenceFailed,
                onRetry: _loadEvidence,
              ),
            ),
          ),

          const SizedBox(height: WolloNetTokens.space4),
          const TibebBand(height: 10, opacity: 0.35),
        ],
      ),
    );
  }
}

class _MoneyBlock extends StatelessWidget {
  const _MoneyBlock({required this.cost, required this.price});
  final AllInCost cost;
  final double price;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(WolloNetTokens.space4),
      decoration: BoxDecoration(
        color: WolloNetTokens.surface50,
        borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in cost.lines)
            Padding(
              padding: const EdgeInsets.only(bottom: WolloNetTokens.space1),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      line.label,
                      style: latinStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: WolloNetTokens.ink600,
                      ),
                    ),
                  ),
                  Text(
                    formatEtb(line.amount),
                    style: latinStyle(
                      size: WolloNetTokens.bodySmallSize,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: WolloNetTokens.space4),
          Row(
            children: [
              Expanded(
                child: Text(
                  "± All-in upfront",
                  style: latinStyle(
                    size: WolloNetTokens.bodySmallSize,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                formatEtb(cost.total),
                style: latinStyle(
                  size: WolloNetTokens.priceSize,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EvidenceSection extends StatelessWidget {
  const _EvidenceSection({
    required this.listing,
    required this.evidence,
    required this.loading,
    required this.failed,
    required this.onRetry,
  });

  final ListingCardModel listing;
  final EvidenceSheet? evidence;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final hasBadge = listing.badge != null;

    if (!hasBadge) {
      final message = switch (listing.badgeIssue) {
        BadgeIssue.expired =>
          "ማረጋገጫው አልፎበታል። This listing's verification has expired and is not being displayed as verified.",
        BadgeIssue.mismatch =>
          "የማስረጃው መረጃ አይገናኝም። The listing points at a verification record that does not match. Not shown as verified.",
        _ =>
          "ይህ ንብረት አልተረጋገጠም። This listing is unverified — there is no evidence to show, and we will not invent one.",
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "ማስረጃ",
            style:
                bodyStyle(size: WolloNetTokens.h2Size, weight: FontWeight.w600),
          ),
          const SizedBox(height: WolloNetTokens.space2),
          Text(
            message,
            style: bodyStyle(
              size: WolloNetTokens.bodySmallSize,
              color: WolloNetTokens.ink600,
            ),
          ),
        ],
      );
    }

    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(WolloNetTokens.space4),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (failed || evidence == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "ማስረጃ",
            style:
                bodyStyle(size: WolloNetTokens.h2Size, weight: FontWeight.w600),
          ),
          const SizedBox(height: WolloNetTokens.space2),
          const Notice(
            kind: NoticeKind.warning,
            child: Text(
              "ማስረጃውን ማንበብ አልተቻለም። The evidence record could not be loaded. The seal above is based on the listing's stored verification, not on this screen.",
            ),
          ),
          const SizedBox(height: WolloNetTokens.space2),
          TextButton(onPressed: onRetry, child: const Text("እንደገና ሞክር")),
        ],
      );
    }

    final e = evidence!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                "ማስረጃ",
                style: bodyStyle(
                    size: WolloNetTokens.h2Size, weight: FontWeight.w600),
              ),
            ),
            if (e.referenceNo != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: WolloNetTokens.surface50,
                  borderRadius:
                      BorderRadius.circular(WolloNetTokens.radiusChip),
                ),
                child: Text(
                  e.referenceNo!,
                  style: latinStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.ink600,
                  ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
          ],
        ),
        const SizedBox(height: WolloNetTokens.space1),
        Text(
          "ይህ ማህተም እንዴት እንደተፈጠረ — ሙሉው መዝገብ።",
          style: bodyStyle(
            size: WolloNetTokens.bodySmallSize,
            color: WolloNetTokens.ink600,
          ),
        ),
        const SizedBox(height: WolloNetTokens.space4),
        _Step(
          number: 1,
          title: "ምን ተመረመረ",
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final f in e.checklist)
                Padding(
                  padding: const EdgeInsets.only(bottom: WolloNetTokens.space1),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FindingGlyph(result: f.result),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: findingLabel(f.item)),
                            if (f.note != null)
                              TextSpan(
                                text: " — ${f.note}",
                                style: bodyStyle(
                                  size: WolloNetTokens.bodySmallSize,
                                  color: WolloNetTokens.ink600,
                                ),
                              ),
                          ]),
                          style: bodyStyle(size: WolloNetTokens.bodySmallSize),
                        ),
                      ),
                    ],
                  ),
                ),
              if (e.checklist.isEmpty)
                Text(
                  "ዝርዝሩ አልተመዘገበም። No checklist was recorded for this check.",
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.ink600,
                  ),
                ),
            ],
          ),
        ),
        _Step(
          number: 2,
          title: "ማን መረመረ",
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: WolloNetTokens.brandPrimary,
                child: Text(
                  initials(e.verifierName ?? ""),
                  style: latinStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.surface0,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: WolloNetTokens.space2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.verifierName ?? "—",
                      style: bodyStyle(
                          size: WolloNetTokens.bodySize,
                          weight: FontWeight.w600),
                    ),
                    Text(
                      "WolloNet field verifier${e.type == null ? "" : " · ${e.type!.replaceAll("_", " ")}"}",
                      style: latinStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: WolloNetTokens.ink600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _Step(
          number: 3,
          title: "መቼ",
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateRow(label: "የተመረመረበት", date: e.performedAt),
              const SizedBox(height: WolloNetTokens.space1),
              _DateRow(label: "የሚያልቅበት", date: e.expiresAt),
            ],
          ),
        ),
        _Step(
          number: 4,
          title: "ሰነድ",
          child: e.reportUrl != null
              ? Text(
                  "ሪፖርቱን ይክፈቱ (PDF) → ${e.reportUrl}",
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.brandPrimary,
                    weight: FontWeight.w600,
                  ),
                )
              : Text(
                  "የጽሑፍ ሪፖርት አልተያያዘም። የማጣቀሻ ቁጥሩ ${e.referenceNo ?? "—"} ነው — ይጠብቁት። No PDF attached; quote the reference number above.",
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.ink600,
                  ),
                ),
        ),
        _Step(
          number: 5,
          title: "ምን አልተመረመረም",
          child: e.limitations.isEmpty
              ? Text(
                  "ገዳቢው ዝርዝር አልተመዘገበም። No limitation list was recorded for this check.",
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.ink600,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final l in e.limitations)
                      Padding(
                        padding: const EdgeInsets.only(
                            bottom: WolloNetTokens.space1),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("— ",
                                style: bodyStyle(
                                    size: WolloNetTokens.bodySmallSize)),
                            Expanded(
                              child: Text(
                                l,
                                style: bodyStyle(
                                    size: WolloNetTokens.bodySmallSize),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.child});
  final int number;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: WolloNetTokens.space4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: WolloNetTokens.ink400),
            ),
            child: Text(
              "$number",
              style: latinStyle(
                size: WolloNetTokens.badgeSize,
                weight: FontWeight.w700,
                color: WolloNetTokens.ink600,
              ),
            ),
          ),
          const SizedBox(width: WolloNetTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: bodyStyle(
                      size: WolloNetTokens.bodySize, weight: FontWeight.w700),
                ),
                const SizedBox(height: WolloNetTokens.space1),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.date});
  final String label;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: bodyStyle(
              size: WolloNetTokens.bodySmallSize,
              color: WolloNetTokens.ink600,
            ),
          ),
        ),
        Text(
          date == null ? "—" : formatDate(date!),
          style: bodyStyle(
              size: WolloNetTokens.bodySmallSize, weight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _FindingGlyph extends StatelessWidget {
  const _FindingGlyph({required this.result});
  final String result;

  @override
  Widget build(BuildContext context) {
    // Fail is the danger red; pass is INK, not green — the green seal is the only
    // green in the app, and a green tick beside "water: pass" would compete with
    // the thing the product is selling.
    final (icon, color) = switch (result) {
      "fail" => (Icons.close, WolloNetTokens.dangerRed),
      "na" => (Icons.remove, WolloNetTokens.ink400),
      _ => (Icons.check, WolloNetTokens.ink900),
    };
    return Icon(icon, size: 15, color: color);
  }
}

String initials(String name) {
  final parts =
      name.trim().split(RegExp(r"\s+")).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return "?";
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

const Map<String, String> _findingLabels = {
  "water": "ውሃ",
  "walls": "ግድግዳ",
  "roof": "ጣሪያ",
  "lease_document": "የሊዝ ሰነድ",
};

String findingLabel(String item) =>
    _findingLabels[item] ?? item.replaceAll("_", " ");
