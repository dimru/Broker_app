// Messages — and the truth about it.
//
// Doc 02's IA lists Messages as a tab, so the tab exists: a five-tab bar with a
// missing middle would be a worse lie than a tab that explains itself. But there
// is no enquiries table, no threads, and no SLA timer behind it yet, so the screen
// says exactly that instead of showing an empty inbox with a "0 unread" badge that
// implies messages would appear here.
//
// The one thing it does offer is real: the phone number a buyer can call today,
// which is the only messaging channel that currently works.

import "package:flutter/material.dart";

import "../../core/theme/tokens.dart";
import "../chrome.dart";
import "../theme.dart";

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const TibebBand(height: 14, opacity: 0.5),
        Padding(
          padding: const EdgeInsets.all(WolloNetTokens.space4),
          child: Text(
            "መልዕክቶች",
            style: bodyStyle(
              size: WolloNetTokens.displaySize,
              weight: FontWeight.w700,
            ),
          ),
        ),
        Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: WolloNetTokens.space4),
          child: EmptyState(
            title: "መልዕክት አልተጨመረም።",
            body:
                "Messages are not built yet. Enquiries, threads and the reply-time promise land after sign-in — we would rather show you this than an inbox that never fills.",
            actionLabel: "ይደውሉ · +251 91 000 0000",
            onAction: () {},
          ),
        ),
      ],
    );
  }
}
