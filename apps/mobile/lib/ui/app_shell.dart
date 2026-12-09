// The app shell: five tabs, per doc 02's IA.
//
//   Home · Search · [Sell] · Messages · Profile
//
// Sell is the centre tab and is visually distinct, because the seller's thumb
// reaches the middle of a phone without shifting grip. That is the only structural
// difference from the doc; everything else is in its listed order.
//
// The shell holds the Outbox, not the screens. A queued listing must survive tab
// switches and the Sell form being disposed, and it must be visible from wherever
// the user is — that is what the sync pill in the app bar is for.

import "package:flutter/material.dart";

import "../core/listing/browse_repository.dart";
import "../core/listing/listing_card.dart";
import "../core/outbox/outbox.dart";
import "../core/theme/tokens.dart";
import "screens/browse_screen.dart";
import "screens/home_screen.dart";
import "screens/listing_detail_screen.dart";
import "screens/messages_screen.dart";
import "screens/profile_screen.dart";
import "screens/sell_screen.dart";
import "theme.dart";

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.repository,
    required this.outbox,
    required this.clientIdFactory,
  });

  final BrowseRepository repository;
  final Outbox outbox;
  final String Function() clientIdFactory;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  /// Home's vertical shortcut and Browse are the same tab with a different
  /// starting filter, so the shell owns the value and Browse reacts to it.
  Vertical? _browseVertical;

  void _openListing(ListingCardModel l) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListingDetailScreen(
          repository: widget.repository,
          listing: l,
        ),
      ),
    );
  }

  void _browse(Vertical v) {
    setState(() {
      _browseVertical = v;
      _index = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(
        repository: widget.repository,
        onOpenListing: _openListing,
        onBrowseVertical: _browse,
      ),
      BrowseScreen(
        repository: widget.repository,
        onOpenListing: _openListing,
        initialVertical: _browseVertical,
      ),
      SellScreen(
        outbox: widget.outbox,
        clientIdFactory: widget.clientIdFactory,
        onQueued: (_) => setState(() {}),
      ),
      const MessagesScreen(),
      ProfileScreen(
        outbox: widget.outbox,
        repositoryConfigured: widget.repository.isConfigured,
      ),
    ];

    // The shell rebuilds when the outbox changes so the pill's count is never
    // stale; the objects are cheap and the screens key off ids.
    final pending = widget.outbox.pendingCount;
    final attention = widget.outbox.needAttention.length;

    return Scaffold(
      appBar: _index == 2
          ? null
          : AppBar(
              backgroundColor: WolloNetTokens.surface0,
              surfaceTintColor: WolloNetTokens.surface0,
              elevation: 0,
              title: Text(
                "WolloNet",
                style: latinStyle(
                  size: WolloNetTokens.h2Size,
                  weight: FontWeight.w700,
                  color: WolloNetTokens.brandPrimary,
                ),
              ),
              actions: [
                if (pending > 0 || attention > 0)
                  Padding(
                    padding:
                        const EdgeInsets.only(right: WolloNetTokens.space3),
                    child: _SyncPill(pending: pending, attention: attention),
                  ),
              ],
            ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: WolloNetTokens.surface0,
        surfaceTintColor: WolloNetTokens.surface0,
        indicatorColor: WolloNetTokens.surface50,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: "ዋና",
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            selectedIcon: Icon(Icons.search),
            label: "ፍለጋ",
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle, size: 30),
            selectedIcon: Icon(Icons.add_circle, size: 30),
            label: "ሽያጭ",
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: "መልዕክት",
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: "መገለጫ",
          ),
        ],
      ),
    );
  }
}

/// SyncStatusPill (doc 03 §8): how much is not up yet, in one tap-safe chip.
/// Ink when work is merely waiting; warning colour when it needs the user — the
/// two must never look alike, because only one of them fixes itself.
class _SyncPill extends StatelessWidget {
  const _SyncPill({required this.pending, required this.attention});
  final int pending;
  final int attention;

  @override
  Widget build(BuildContext context) {
    final needsYou = attention > 0;
    return Semantics(
      label: needsYou
          ? "$attention need you, $pending waiting"
          : "$pending waiting to post",
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: needsYou ? WolloNetTokens.surface50 : WolloNetTokens.ink900,
          borderRadius: BorderRadius.circular(WolloNetTokens.radiusPill),
          border:
              needsYou ? Border.all(color: WolloNetTokens.warningText) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              needsYou ? Icons.error_outline : Icons.cloud_upload_outlined,
              size: 14,
              color: needsYou
                  ? WolloNetTokens.warningText
                  : WolloNetTokens.surface0,
            ),
            const SizedBox(width: 5),
            Text(
              "$pending",
              style: latinStyle(
                size: WolloNetTokens.badgeSize + 1,
                weight: FontWeight.w700,
                color: needsYou
                    ? WolloNetTokens.warningText
                    : WolloNetTokens.surface0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
