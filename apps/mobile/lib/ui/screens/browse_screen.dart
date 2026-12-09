// Browse — the search surface. Same filters as the web's /browse, but the controls
// are the ones a thumb can actually hit on a phone: chips for verticals, a bottom
// sheet for price/lease/sort, and the list occupies the screen.
//
// The two rules that matter, both from doc 03:
//   · an empty result offers a human exit — a real phone number, not "contact
//     support" (R5);
//   · a failed read says so and offers retry; it never renders a stale seal.

import "package:flutter/material.dart";

import "../../core/listing/browse_repository.dart";
import "../../core/listing/listing_card.dart";
import "../../core/theme/tokens.dart";
import "../chrome.dart";
import "../listing_card.dart";
import "../theme.dart";

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({
    super.key,
    required this.repository,
    required this.onOpenListing,
    this.initialVertical,
  });

  final BrowseRepository repository;
  final void Function(ListingCardModel) onOpenListing;
  final Vertical? initialVertical;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  Vertical? _vertical;
  String? _subCity;
  double? _maxPrice;
  int? _minLease;
  String? _sort;
  BrowseResult? _result;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _vertical = widget.initialVertical;
    _load();
  }

  @override
  void didUpdateWidget(covariant BrowseScreen old) {
    super.didUpdateWidget(old);
    // Tapping a vertical on Home while already on Browse must change the filter,
    // not silently do nothing.
    if (widget.initialVertical != old.initialVertical &&
        widget.initialVertical != _vertical) {
      setState(() => _vertical = widget.initialVertical);
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await widget.repository.browse(BrowseFilters(
      vertical: _vertical,
      subCity: _subCity,
      maxPriceEtb: _maxPrice,
      minLeaseYears: _minLease,
      sort: _sort,
    ));
    if (!mounted) return;
    setState(() {
      _result = r;
      _loading = false;
    });
  }

  Future<void> _openFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _FilterSheet(
        subCity: _subCity,
        maxPrice: _maxPrice,
        minLease: _minLease,
        sort: _sort,
        onApply: (subCity, maxPrice, minLease, sort) {
          setState(() {
            _subCity = subCity;
            _maxPrice = maxPrice;
            _minLease = minLease;
            _sort = sort;
          });
          Navigator.of(ctx).pop();
          _load();
        },
        onClear: () {
          setState(() {
            _subCity = null;
            _maxPrice = null;
            _minLease = null;
            _sort = null;
          });
          Navigator.of(ctx).pop();
          _load();
        },
      ),
    );
  }

  bool get _hasFilters =>
      _subCity != null ||
      _maxPrice != null ||
      _minLease != null ||
      _sort != null;

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final rows = r?.listings ?? const <ListingCardModel>[];

    return Column(
      children: [
        if (r != null && r.offline)
          OfflineBanner(message: r.error ?? "No connection.", onRetry: _load),

        // Verticals as chips — one row, scrollable, thumb-height.
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: WolloNetTokens.space4,
              vertical: WolloNetTokens.space2,
            ),
            children: [
              _Chip(
                label: "ሁሉም",
                selected: _vertical == null,
                onTap: () {
                  setState(() => _vertical = null);
                  _load();
                },
              ),
              for (final v in Vertical.values)
                _Chip(
                  label: verticalLabels[v]!.am,
                  selected: _vertical == v,
                  onTap: () {
                    setState(() => _vertical = v);
                    _load();
                  },
                ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(
            WolloNetTokens.space4,
            0,
            WolloNetTokens.space4,
            WolloNetTokens.space2,
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _openFilters,
                icon: const Icon(Icons.tune, size: 18),
                label: Text(_hasFilters ? "ማጣሪያዎች · ኦን" : "ማጣሪያዎች"),
              ),
              const Spacer(),
              if (r != null && r.configured && r.error == null)
                Text(
                  "${rows.length} ውጤቶች",
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.ink600,
                  ),
                ),
            ],
          ),
        ),

        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : r == null
                    ? const SizedBox.shrink()
                    : !r.configured
                        ? ListView(children: const [
                            Padding(
                              padding: EdgeInsets.all(WolloNetTokens.space4),
                              child: Notice(
                                child: Text(
                                  "ውቅር አልተጫነም። Supabase keys are not set for this build.",
                                ),
                              ),
                            ),
                          ])
                        : r.error != null && !r.offline
                            ? ListView(children: [
                                Padding(
                                  padding: const EdgeInsets.all(
                                      WolloNetTokens.space4),
                                  child: Column(children: [
                                    Notice(
                                      kind: NoticeKind.error,
                                      child: Text(r.error!),
                                    ),
                                    const SizedBox(
                                        height: WolloNetTokens.space2),
                                    TextButton(
                                      onPressed: _load,
                                      child: const Text("እንደገና ሞክር"),
                                    ),
                                  ]),
                                ),
                              ])
                            : rows.isEmpty
                                ? ListView(children: [
                                    EmptyState(
                                      title: "በዚህ ማጣሪያ ምንም አልተገኘም።",
                                      body:
                                          "Nothing matches these filters. Widen the price, or ask us — a person answers.",
                                      actionLabel: "ማጣሪያዎችን አጽዳ",
                                      onAction: () {
                                        setState(() {
                                          _vertical = null;
                                          _subCity = null;
                                          _maxPrice = null;
                                          _minLease = null;
                                          _sort = null;
                                        });
                                        _load();
                                      },
                                      secondaryLabel: "ይደውሉ · +251 91 000 0000",
                                      onSecondary: () {},
                                    ),
                                  ])
                                : ListView.separated(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                      WolloNetTokens.space4,
                                      0,
                                      WolloNetTokens.space4,
                                      WolloNetTokens.space6,
                                    ),
                                    itemCount: rows.length,
                                    separatorBuilder: (_, __) => const SizedBox(
                                        height: WolloNetTokens.space3),
                                    itemBuilder: (_, i) => ListingCard(
                                      listing: rows[i],
                                      onTap: () =>
                                          widget.onOpenListing(rows[i]),
                                    ),
                                  ),
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: WolloNetTokens.space2),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        // Selected chip is ink, not green: green belongs to the seal alone.
        selectedColor: WolloNetTokens.ink900,
        labelStyle: bodyStyle(
          size: WolloNetTokens.bodySmallSize,
          color: selected ? WolloNetTokens.surface0 : WolloNetTokens.ink900,
        ),
        backgroundColor: WolloNetTokens.surface0,
        side: const BorderSide(color: WolloNetTokens.border200),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WolloNetTokens.radiusPill),
        ),
        showCheckmark: false,
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.subCity,
    required this.maxPrice,
    required this.minLease,
    required this.sort,
    required this.onApply,
    required this.onClear,
  });

  final String? subCity;
  final double? maxPrice;
  final int? minLease;
  final String? sort;
  final void Function(String?, double?, int?, String?) onApply;
  final VoidCallback onClear;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _subCity = widget.subCity;
  late final TextEditingController _price =
      TextEditingController(text: widget.maxPrice?.round().toString() ?? "");
  late final TextEditingController _lease =
      TextEditingController(text: widget.minLease?.toString() ?? "");
  late String? _sort = widget.sort;

  @override
  void dispose() {
    _price.dispose();
    _lease.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: WolloNetTokens.space4,
        right: WolloNetTokens.space4,
        bottom:
            MediaQuery.of(context).viewInsets.bottom + WolloNetTokens.space4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "ማጣሪያዎች",
            style:
                bodyStyle(size: WolloNetTokens.h2Size, weight: FontWeight.w700),
          ),
          const SizedBox(height: WolloNetTokens.space4),
          Text("ክፍለ ከተማ",
              style: bodyStyle(
                  size: WolloNetTokens.bodySmallSize,
                  color: WolloNetTokens.ink600)),
          const SizedBox(height: WolloNetTokens.space1),
          DropdownButtonFormField<String?>(
            initialValue: _subCity,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text("ሁሉም")),
              for (final s in fixtureSubCities)
                DropdownMenuItem<String?>(value: s, child: Text(s)),
            ],
            onChanged: (v) => setState(() => _subCity = v),
          ),
          const SizedBox(height: WolloNetTokens.space3),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "እስከ (ብር)",
                      style: bodyStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: WolloNetTokens.ink600,
                      ),
                    ),
                    const SizedBox(height: WolloNetTokens.space1),
                    TextField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                        hintText: "12000",
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: WolloNetTokens.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "ቢያንስ የሊዝ ዓመት",
                      style: bodyStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: WolloNetTokens.ink600,
                      ),
                    ),
                    const SizedBox(height: WolloNetTokens.space1),
                    TextField(
                      controller: _lease,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                        hintText: "0",
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: WolloNetTokens.space3),
          Text("ቅደም ተከተል",
              style: bodyStyle(
                  size: WolloNetTokens.bodySmallSize,
                  color: WolloNetTokens.ink600)),
          const SizedBox(height: WolloNetTokens.space1),
          DropdownButtonFormField<String?>(
            initialValue: _sort,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: const [
              DropdownMenuItem<String?>(value: null, child: Text("አዲስ")),
              DropdownMenuItem<String?>(
                  value: "price_asc", child: Text("ዝቅተኛ ዋጋ")),
              DropdownMenuItem<String?>(
                  value: "price_desc", child: Text("ከፍተኛ ዋጋ")),
              DropdownMenuItem<String?>(
                  value: "verified", child: Text("የተረጋገጡ መጀመሪያ")),
            ],
            onChanged: (v) => setState(() => _sort = v),
          ),
          const SizedBox(height: WolloNetTokens.space4),
          Row(
            children: [
              TextButton(onPressed: widget.onClear, child: const Text("አጽዳ")),
              const Spacer(),
              FilledButton(
                onPressed: () => widget.onApply(
                  _subCity,
                  double.tryParse(_price.text),
                  int.tryParse(_lease.text),
                  _sort,
                ),
                child: const Text("አጣራ"),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
