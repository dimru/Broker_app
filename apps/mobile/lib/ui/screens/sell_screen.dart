// Sell — the screen the outbox was built for.
//
// The promise this screen makes, and must not break: write a listing with no
// signal, and it posts when you are back on. The UI therefore never blocks on the
// network. "Save" enqueues into the outbox and returns immediately; the status of
// every queued listing is visible on Home's sync pill (and here, in words).
//
// What this screen deliberately does NOT do: publish. Tier A needs a verification
// before it can go live (publish_listing refuses it, I-L3), so the phone offers
// the same shape as the web — save, then the next step is stated — instead of a
// button that the database would reject.
//
// v1 has no photos, matching the web decision; the copy says so rather than
// leaving the seller to discover it.

import "package:flutter/material.dart";

import "../../core/listing/listing_card.dart";
import "../../core/outbox/outbox.dart";
import "../../core/theme/tokens.dart";
import "../chrome.dart";
import "../theme.dart";

class SellScreen extends StatefulWidget {
  const SellScreen({
    super.key,
    required this.outbox,
    required this.clientIdFactory,
    this.onQueued,
  });

  final Outbox outbox;

  /// Injected so tests are deterministic; production passes a UUID v4 factory.
  final String Function() clientIdFactory;

  final void Function(OutboxEntry)? onQueued;

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _description = TextEditingController();
  final _lease = TextEditingController();
  Vertical _vertical = Vertical.rental;
  String? _subCity;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _description.dispose();
    _lease.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    final price = double.tryParse(_price.text.trim());

    // The same validation the server enforces (sell-core.mjs), run first so the
    // seller hears about a problem now rather than as a rejected write later.
    if (title.length < 4) {
      setState(() =>
          _error = "ርዕሱ ቢያንስ 4 ፊደል ይሁን። A title needs at least 4 characters.");
      return;
    }
    if (title.length > 140) {
      setState(() => _error =
          "ርዕሱ ከ140 ፊደል አይበልጥ። A title may not exceed 140 characters.");
      return;
    }
    if (price == null || price < 0) {
      setState(() =>
          _error = "ዋጋ ያስፈልጋል። A price is required and cannot be negative.");
      return;
    }
    if (_subCity == null) {
      setState(() => _error = "ክፍለ ከተማ ይምረጡ። Choose a sub-city.");
      return;
    }
    final leaseText = _lease.text.trim();
    final lease = leaseText.isEmpty ? null : int.tryParse(leaseText);
    if (leaseText.isNotEmpty && (lease == null || lease < 0 || lease > 99)) {
      setState(() => _error =
          "የሊዝ ዓመት 0–99 መሆን አለበት። Lease years must be between 0 and 99.");
      return;
    }

    final clientId = widget.clientIdFactory();
    final entry = widget.outbox.enqueue(
      clientId: clientId,
      kind: OutboxKind.createListing,
      entityKey: "listing:$clientId",
      payload: {
        "client_id": clientId,
        "vertical": _vertical.wire,
        "title": title,
        "price_etb": price,
        "sub_city": _subCity,
        "description":
            _description.text.trim().isEmpty ? null : _description.text.trim(),
        if (lease != null) "lease_years_remaining": lease,
      },
    );

    setState(() => _error = null);
    _title.clear();
    _price.clear();
    _description.clear();
    _lease.clear();
    widget.onQueued?.call(entry);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: WolloNetTokens.ink900,
        content: Text(
          "ተቀመጠ። መስመር ሲመጣ ይላካል። Saved — it will post when you are back on.",
          style: bodyStyle(
            size: WolloNetTokens.bodySmallSize,
            color: WolloNetTokens.surface0,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pending = widget.outbox.pendingCount;
    final attention = widget.outbox.needAttention;

    return ListView(
      padding: const EdgeInsets.only(bottom: WolloNetTokens.space6),
      children: [
        const TibebBand(height: 14, opacity: 0.5),
        Padding(
          padding: const EdgeInsets.all(WolloNetTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "ማስታወቂያ ያስገቡ",
                style: bodyStyle(
                  size: WolloNetTokens.displaySize,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: WolloNetTokens.space2),
              Text(
                "ያለ መስመር ይጻፉ። መስመር ሲመጣ በራሱ ይላካል። Write it now; it posts when you are back on.",
                style: bodyStyle(
                  size: WolloNetTokens.bodySmallSize,
                  color: WolloNetTokens.ink600,
                ),
              ),
              const SizedBox(height: WolloNetTokens.space2),
              const Notice(
                child: Text(
                  "v1 ፎቶ የለም። ጽሑፍና ዋጋ ብቻ። No photos in v1 — text and price only; photos are coming, and we would rather say so than half-build them.",
                ),
              ),
            ],
          ),
        ),

        // The outbox, in the user's words rather than a developer's.
        if (pending > 0 || attention.isNotEmpty)
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
            child: Container(
              padding: const EdgeInsets.all(WolloNetTokens.space3),
              decoration: BoxDecoration(
                color: WolloNetTokens.surface50,
                borderRadius: BorderRadius.circular(WolloNetTokens.radiusCard),
                border: Border.all(
                  color: attention.isEmpty
                      ? WolloNetTokens.border200
                      : WolloNetTokens.warningText,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    attention.isEmpty
                        ? Icons.cloud_upload_outlined
                        : Icons.error_outline,
                    size: 20,
                    color: attention.isEmpty
                        ? WolloNetTokens.ink600
                        : WolloNetTokens.warningText,
                  ),
                  const SizedBox(width: WolloNetTokens.space2),
                  Expanded(
                    child: Text(
                      attention.isEmpty
                          ? "$pending ማስታወቂያ ለመላክ ይጠብቃል። $pending waiting to post."
                          : "${attention.length} ማስታወቂያ እንዲስተካከል ይፈልጋል። ${attention.length} need you: ${attention.first.reason ?? ""}",
                      style: bodyStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: attention.isEmpty
                            ? WolloNetTokens.ink600
                            : WolloNetTokens.warningText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        Padding(
          padding: const EdgeInsets.all(WolloNetTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("ምድብ", style: _labelStyle),
              const SizedBox(height: WolloNetTokens.space1),
              Wrap(
                spacing: WolloNetTokens.space2,
                children: [
                  for (final v in Vertical.values)
                    ChoiceChip(
                      label: Text(verticalLabels[v]!.am),
                      selected: _vertical == v,
                      showCheckmark: false,
                      selectedColor: WolloNetTokens.ink900,
                      labelStyle: bodyStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: _vertical == v
                            ? WolloNetTokens.surface0
                            : WolloNetTokens.ink900,
                      ),
                      onSelected: (_) => setState(() => _vertical = v),
                    ),
                ],
              ),
              const SizedBox(height: WolloNetTokens.space4),
              Text("ርዕስ", style: _labelStyle),
              const SizedBox(height: WolloNetTokens.space1),
              TextField(
                controller: _title,
                maxLength: 140,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                  hintText: "3 መኝታ ቤት፣ የካ",
                ),
              ),
              Text("ዋጋ (ብር)", style: _labelStyle),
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
              const SizedBox(height: WolloNetTokens.space4),
              Text("ክፍለ ከተማ", style: _labelStyle),
              const SizedBox(height: WolloNetTokens.space1),
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                hint: const Text("ምረጥ"),
                items: [
                  for (final s in fixtureSubCities)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() => _subCity = v),
              ),
              const SizedBox(height: WolloNetTokens.space4),
              if (_vertical == Vertical.rental) ...[
                Text("የሊዝ ዓመት ቀሪ", style: _labelStyle),
                const SizedBox(height: WolloNetTokens.space1),
                TextField(
                  controller: _lease,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    hintText: "0–99",
                  ),
                ),
                const SizedBox(height: WolloNetTokens.space4),
              ],
              Text("መግለጫ", style: _labelStyle),
              const SizedBox(height: WolloNetTokens.space1),
              TextField(
                controller: _description,
                maxLines: 4,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: "ስለ ንብረቱ ያብራሩ…",
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: WolloNetTokens.space3),
                Notice(
                  kind: NoticeKind.error,
                  child: Text(_error!),
                ),
              ],
              const SizedBox(height: WolloNetTokens.space4),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    minimumSize:
                        const Size.fromHeight(WolloNetTokens.touchMinTarget),
                  ),
                  child: Text(
                    "ረቂቅ አስቀምጥ",
                    style: bodyStyle(
                      size: WolloNetTokens.bodySize,
                      weight: FontWeight.w700,
                      color: WolloNetTokens.surface0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: WolloNetTokens.space2),
              Text(
                "መታየት የሚጀምረው ከረቂቅ በኋላ ነው። Tier A (ኪራይ) ከመታየቱ በፊት ማረጋገጫ ይፈልጋል። Publishing comes after the draft; a rental needs verification before it can go live.",
                style: bodyStyle(
                  size: WolloNetTokens.bodySmallSize,
                  color: WolloNetTokens.ink600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  TextStyle get _labelStyle => bodyStyle(
        size: WolloNetTokens.bodySmallSize,
        weight: FontWeight.w600,
        color: WolloNetTokens.ink600,
      );
}
