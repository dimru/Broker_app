// Profile — and the honest sign-in state.
//
// OTP is deferred on the web, and it is deferred here for the same reason: nothing
// behind it can be made honest until a phone number can be verified. So this screen
// does the one thing that is true — it says sign-in is not here yet, and it says
// what works without it — rather than showing a disabled "Sign in" button that
// implies a feature.
//
// When OTP lands, this screen becomes the place the seller sees their own listings
// (the phone's answer to the web's /my). The outbox summary is already here, so a
// queued listing is visible without an account — which is the product promise.

import "package:flutter/material.dart";

import "../../core/outbox/outbox.dart";
import "../../core/theme/tokens.dart";
import "../chrome.dart";
import "../theme.dart";

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.outbox,
    required this.repositoryConfigured,
  });

  final Outbox outbox;
  final bool repositoryConfigured;

  @override
  Widget build(BuildContext context) {
    final pending = outbox.pendingCount;
    final attention = outbox.needAttention;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const TibebBand(height: 14, opacity: 0.5),
        Padding(
          padding: const EdgeInsets.all(WolloNetTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "መገለጫ",
                style: bodyStyle(
                  size: WolloNetTokens.displaySize,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: WolloNetTokens.space4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(WolloNetTokens.space4),
                decoration: BoxDecoration(
                  color: WolloNetTokens.surface50,
                  borderRadius:
                      BorderRadius.circular(WolloNetTokens.radiusCard),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person_outline,
                            size: 22, color: WolloNetTokens.ink600),
                        const SizedBox(width: WolloNetTokens.space2),
                        Text(
                          "መግቢያ አልተጨመረም",
                          style: bodyStyle(
                            size: WolloNetTokens.bodySize,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: WolloNetTokens.space2),
                    Text(
                      "Sign-in is not built yet. Browsing, seals, evidence and saving a listing offline all work without an account — when sign-in lands you will find your own listings here.",
                      style: bodyStyle(
                        size: WolloNetTokens.bodySmallSize,
                        color: WolloNetTokens.ink600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: WolloNetTokens.space4),
              Text(
                "ያልተላኩ",
                style: bodyStyle(
                  size: WolloNetTokens.h2Size,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: WolloNetTokens.space2),
              if (pending == 0)
                Text(
                  "ምንም አልተቀመጠም። Nothing is waiting to post.",
                  style: bodyStyle(
                    size: WolloNetTokens.bodySmallSize,
                    color: WolloNetTokens.ink600,
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(WolloNetTokens.space3),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: attention.isEmpty
                          ? WolloNetTokens.border200
                          : WolloNetTokens.warningText,
                    ),
                    borderRadius:
                        BorderRadius.circular(WolloNetTokens.radiusCard),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e
                          in outbox.entries.where((e) => !e.isTerminal))
                        Padding(
                          padding: const EdgeInsets.only(
                              bottom: WolloNetTokens.space1),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                e.needsAttention
                                    ? Icons.error_outline
                                    : Icons.schedule,
                                size: 16,
                                color: e.needsAttention
                                    ? WolloNetTokens.warningText
                                    : WolloNetTokens.ink600,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (e.payload["title"] as String?) ??
                                          e.clientId,
                                      style: bodyStyle(
                                        size: WolloNetTokens.bodySmallSize,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      _statusLine(e),
                                      style: bodyStyle(
                                        size: WolloNetTokens.bodySmallSize,
                                        color: e.needsAttention
                                            ? WolloNetTokens.warningText
                                            : WolloNetTokens.ink600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: WolloNetTokens.space4),
              Text(
                "ስለ መተግበሪያው",
                style: bodyStyle(
                  size: WolloNetTokens.h2Size,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: WolloNetTokens.space2),
              Text(
                "WolloNet · Dessie, Amhara. አረንጓዴ ማህተም ማስረጃውን ይከፍታል።",
                style: bodyStyle(
                  size: WolloNetTokens.bodySmallSize,
                  color: WolloNetTokens.ink600,
                ),
              ),
              const SizedBox(height: WolloNetTokens.space1),
              Text(
                repositoryConfigured
                    ? "Live data: this build is connected to staging."
                    : "No data source configured in this build — empty is honest, not broken.",
                style: latinStyle(
                  size: WolloNetTokens.bodySmallSize,
                  color: WolloNetTokens.ink400,
                ),
              ),
            ],
          ),
        ),
        const TibebBand(height: 10, opacity: 0.35),
      ],
    );
  }

  String _statusLine(OutboxEntry e) => switch (e.status) {
        OutboxStatus.pending => "ይላካል — waiting to post",
        OutboxStatus.sending => "በመላክ ላይ — posting",
        OutboxStatus.stalled => "አይሄድም — ${e.lastError ?? "not going through"}",
        OutboxStatus.rejected => e.reason ?? "The server refused this.",
        OutboxStatus.done => "ተልኳል — posted",
      };
}
