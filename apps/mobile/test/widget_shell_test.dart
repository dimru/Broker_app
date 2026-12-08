// Widget tests for the shell.
//
// These exist because "it compiles" is not "it renders". They run on a headless
// Flutter test binary — no emulator — and pin the three things that would be
// embarrassing to get wrong on a phone:
//
//   1. the five-tab bar exists in the doc's order;
//   2. the Sell screen actually enqueues into the outbox (the app's core promise);
//   3. the seal inside a card does NOT paint green without evidence, checked by
//      finding the widget and asserting on the string it renders.

import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:wollonet_mobile/core/badge/badge_rule.dart";
import "package:wollonet_mobile/core/listing/browse_repository.dart";
import "package:wollonet_mobile/core/listing/listing_card.dart";
import "package:wollonet_mobile/core/outbox/outbox.dart";
import "package:wollonet_mobile/ui/app_shell.dart";
import "package:wollonet_mobile/ui/listing_card.dart";
import "package:wollonet_mobile/ui/screens/sell_screen.dart";
import "package:wollonet_mobile/ui/theme.dart";
import "package:wollonet_mobile/ui/verification_badge.dart";

/// A repository with no config: every screen renders its honest empty state and
/// nothing touches the network. Widget tests must not depend on staging.
BrowseRepository offlineRepo() => BrowseRepository(baseUrl: "", anonKey: "");

/// The screens assume what AppShell gives them: a Scaffold (for SnackBars and
/// ink) inside a MaterialApp. Wrapping in a bare MaterialApp tested a tree the app
/// never builds, which is how the first run produced ChoiceChip "No Material
/// widget found" failures that had nothing to do with the app.
Widget wrap(Widget child) =>
    MaterialApp(theme: wolloNetTheme(), home: Scaffold(body: child));

/// Sizes the test surface to a phone. Call at the start of any test whose layout
/// depends on height (the five-tab bar, the sell form).
void usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625; // 411 x 891 logical
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group("app shell", () {
    testWidgets("five tabs, in the doc's order, with Sell in the middle",
        (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(MaterialApp(
        theme: wolloNetTheme(),
        home: AppShell(
          repository: offlineRepo(),
          outbox: Outbox(),
          clientIdFactory: () => "c-1",
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text("ዋና"), findsOneWidget); // Home
      expect(find.text("ፍለጋ"), findsOneWidget); // Search
      expect(find.text("ሽያጭ"), findsOneWidget); // Sell
      expect(find.text("መልዕክት"), findsOneWidget); // Messages
      expect(find.text("መገለጫ"), findsOneWidget); // Profile

      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.destinations.length, 5);
      expect(bar.selectedIndex, 0);
    });

    testWidgets("switching to Sell shows the form", (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(MaterialApp(
        theme: wolloNetTheme(),
        home: AppShell(
          repository: offlineRepo(),
          outbox: Outbox(),
          clientIdFactory: () => "c-1",
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text("ሽያጭ"));
      await tester.pumpAndSettle();

      expect(find.text("ማስታወቂያ ያስገቡ"), findsWidgets);
      expect(find.text("ረቂቅ አስቀምጥ"), findsOneWidget);
    });

    testWidgets("the honest sign-in state is on Profile, not a fake button",
        (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(MaterialApp(
        theme: wolloNetTheme(),
        home: AppShell(
          repository: offlineRepo(),
          outbox: Outbox(),
          clientIdFactory: () => "c-1",
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text("መገለጫ"));
      await tester.pumpAndSettle();

      expect(find.text("መግቢያ አልተጨመረም"), findsOneWidget);
      // There must be no enabled "Sign in" affordance implying a feature.
      expect(find.widgetWithText(FilledButton, "ግባ"), findsNothing);
    });
  });

  group("sell screen enqueues into the outbox", () {
    testWidgets("a valid listing becomes an outbox entry immediately",
        (tester) async {
      final outbox = Outbox(clock: () => DateTime.parse("2026-12-05T12:00:00Z"));
      usePhoneViewport(tester);
      await tester.pumpWidget(wrap(SellScreen(
        outbox: outbox,
        clientIdFactory: () => "11111111-2222-4333-8444-555555555555",
      )));

      // Title, price, sub-city. The rental lease field is optional.
      await tester.enterText(find.byType(TextField).at(0), "የካ ሁለት መኝታ ቤት");
      await tester.enterText(find.byType(TextField).at(1), "15000");

      // The form is taller than the 800x600 test viewport, so the sub-city
      // dropdown and the save button must be scrolled to — which is also what a
      // real thumb does on a phone.
      final dropdown = find.byType(DropdownButtonFormField<String>);
      await tester.scrollUntilVisible(dropdown, 120,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Yeka").last);
      await tester.pumpAndSettle();

      // scrollUntilVisible stops as soon as the widget is *partially* visible,
      // which leaves the button's centre below the fold and makes the tap miss.
      // Scroll to the end of the list instead: the button is the last thing in it.
      await tester.dragUntilVisible(
        find.widgetWithText(FilledButton, "ረቂቅ አስቀምጥ"),
        find.byType(Scrollable).first,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, "ረቂቅ አስቀምጥ"));
      await tester.pumpAndSettle();

      expect(outbox.entries.length, 1);
      final e = outbox.entries.single;
      expect(e.clientId, "11111111-2222-4333-8444-555555555555");
      expect(e.kind, OutboxKind.createListing);
      expect(e.payload["title"], "የካ ሁለት መኝታ ቤት");
      expect(e.payload["price_etb"], 15000.0);
      expect(e.payload["sub_city"], "Yeka");
      expect(e.payload["vertical"], "rental");
      expect(e.status, OutboxStatus.pending);
    });

    testWidgets("an invalid listing is refused with a sentence, not silently",
        (tester) async {
      final outbox = Outbox();
      usePhoneViewport(tester);
      await tester.pumpWidget(wrap(SellScreen(
        outbox: outbox,
        clientIdFactory: () => "c-1",
      )));

      // No title, no price: press save. On a phone the button sits below the
      // fold, so scroll to it the way a thumb would, then look for the error in
      // the place it actually appears — directly above the button the user just
      // pressed, not at the top of the form.
      // scrollUntilVisible stops as soon as the widget is *partially* visible,
      // which leaves the button's centre below the fold and makes the tap miss.
      // Scroll to the end of the list instead: the button is the last thing in it.
      await tester.dragUntilVisible(
        find.widgetWithText(FilledButton, "ረቂቅ አስቀምጥ"),
        find.byType(Scrollable).first,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, "ረቂቅ አስቀምጥ"));
      await tester.pumpAndSettle();

      expect(outbox.entries, isEmpty, reason: "invalid input must not queue");
      // skipOffstage: false because the error sits just above the save button,
      // which was scrolled to the bottom edge; the widget is in the tree and on
      // screen to a user, but the finder's default treats the partially-scrolled
      // row as offstage.
      expect(
        find.textContaining("ርዕሱ ቢያንስ", skipOffstage: false),
        findsOneWidget,
        reason: "it must say what is wrong, in Amharic",
      );
    });
  });

  group("VerificationBadge refuses to paint a fake seal", () {
    testWidgets("no evidence renders the unverified label, never verified",
        (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(wrap(const Scaffold(
        body: VerificationBadge(badge: null, issue: BadgeIssue.noEvidence),
      )));
      expect(find.text("ያልተረጋገጠ"), findsOneWidget);
      expect(find.text("የተረጋገጠ"), findsNothing);
    });

    testWidgets("expired renders its own state, not grey", (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(wrap(const Scaffold(
        body: VerificationBadge(badge: null, issue: BadgeIssue.expired),
      )));
      expect(find.text("ማረጋገጫው አልፎበታል"), findsOneWidget);
    });

    testWidgets("real evidence names the verifier and the date", (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(wrap(Scaffold(
        body: VerificationBadge(
          badge: Evidence(
            status: EvidenceStatus.passed,
            assignedToName: "Hanna Tesfaye",
            performedAt: DateTime.parse("2026-12-03T09:00:00Z").toUtc(),
            expiresAt: DateTime.parse("2027-03-03T09:00:00Z").toUtc(),
            referenceNo: "VRF-2026-000123",
          ),
          issue: BadgeIssue.none,
        ),
      )));
      expect(find.text("የተረጋገጠ"), findsOneWidget);
      expect(find.textContaining("Hanna Tesfaye"), findsOneWidget);
    });
  });

  group("ListingCard", () {
    final verified = ListingCardModel(
      id: "x",
      vertical: Vertical.rental,
      tier: Tier.a,
      title: "3-bedroom flat",
      priceEtb: 12000,
      subCity: "Bole",
      badge: Evidence(
        status: EvidenceStatus.passed,
        assignedToName: "Hanna Tesfaye",
        performedAt: DateTime.parse("2026-12-01T00:00:00Z").toUtc(),
        expiresAt: DateTime.parse("2027-01-01T00:00:00Z").toUtc(),
        referenceNo: "R1",
      ),
      badgeIssue: BadgeIssue.none,
      allIn: const AllInCost(
        advance: 36000,
        deposit: 12000,
        utilities: 800,
        total: 48800,
        lines: [
          CostLine("3 months advance", 36000),
          CostLine("Deposit", 12000),
          CostLine("First month utilities", 800),
        ],
      ),
      bedrooms: 3,
      furnished: false,
      leaseYearsRemaining: 42,
      description: null,
    );

    testWidgets("shows price, unit and the all-in total", (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(wrap(Scaffold(
        body: ListView(children: [ListingCard(listing: verified)]),
      )));
      expect(find.text("12,000 ብር"), findsOneWidget);
      expect(find.text("በወር"), findsOneWidget);
      expect(find.textContaining("48,800 ብር"), findsOneWidget);
      expect(find.text("Bole · ኪራይ"), findsOneWidget);
    });

    testWidgets("a Tier B card has no all-in line", (tester) async {
      const tierB = ListingCardModel(
        id: "y",
        vertical: Vertical.goods,
        tier: Tier.b,
        title: "Fridge",
        priceEtb: 18000,
        subCity: "Kirkos",
        badge: null,
        badgeIssue: BadgeIssue.noEvidence,
        allIn: null,
        bedrooms: null,
        furnished: null,
        leaseYearsRemaining: null,
        description: null,
      );
      usePhoneViewport(tester);
      await tester.pumpWidget(wrap(Scaffold(
        body: ListView(children: [ListingCard(listing: tierB)]), // ignore: prefer_const_constructors
      )));
      expect(find.textContaining("All-in"), findsNothing);
      expect(find.text("ያልተረጋገጠ"), findsOneWidget);
    });
  });
}
