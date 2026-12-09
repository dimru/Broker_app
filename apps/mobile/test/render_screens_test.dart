// Renders the real screens to PNG so a human can look at them.
//
// This is not an assertion suite — it is a render harness. It builds the actual
// widget tree with real staging-shaped data, loads a real Ethiopic font (the test
// environment ships none, so without this every Amharic glyph is a tofu box and
// the screenshots would be worthless), captures the surface, and writes it under
// docs/screenshots/. Run with:
//
//   flutter test test/render_screens_test.dart --update-goldens
//
// or simply `flutter test test/render_screens_test.dart` — it writes files either
// way. Widget tests always render; this just keeps what they rendered.

import "dart:io";
import "dart:ui" as ui;

import "package:flutter/material.dart";
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:wollonet_mobile/core/badge/badge_rule.dart";
import "package:wollonet_mobile/core/listing/listing_card.dart";
import "package:wollonet_mobile/core/outbox/outbox.dart";
import "package:wollonet_mobile/ui/app_shell.dart";
import "package:wollonet_mobile/ui/screens/listing_detail_screen.dart";
import "package:wollonet_mobile/ui/screens/sell_screen.dart";
import "package:wollonet_mobile/ui/theme.dart";
import "package:wollonet_mobile/core/listing/browse_repository.dart";

// ── Fixtures: transcribed from staging, so a screenshot shows what a user sees ──

Evidence verified(String ref) => Evidence(
      status: EvidenceStatus.passed,
      assignedToName: "Hanna Tesfaye",
      performedAt: DateTime.parse("2026-12-07T05:37:28Z").toUtc(),
      expiresAt: DateTime.parse("2027-03-07T05:37:28Z").toUtc(),
      referenceNo: ref,
    );

final flat = ListingCardModel(
  id: "b0000000-0000-4000-8000-000000000001",
  vertical: Vertical.rental,
  tier: Tier.a,
  title: "[FIXTURE] 3-bedroom flat, Alem Tena",
  priceEtb: 12000,
  subCity: "Bole",
  badge: verified("VRF-2026-000003"),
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

final oneBed = ListingCardModel(
  id: "b0000000-0000-4000-8000-000000000002",
  vertical: Vertical.rental,
  tier: Tier.a,
  title: "[FIXTURE] 1-bedroom, Yeka hills",
  priceEtb: 6500,
  subCity: "Yeka",
  badge: verified("VRF-2026-000004"),
  badgeIssue: BadgeIssue.none,
  allIn: const AllInCost(
    advance: 13000,
    deposit: 6500,
    utilities: 400,
    total: 19900,
    lines: [
      CostLine("2 months advance", 13000),
      CostLine("Deposit", 6500),
      CostLine("First month utilities", 400),
    ],
  ),
  bedrooms: 1,
  furnished: true,
  leaseYearsRemaining: 8,
  description: null,
);

const fridge = ListingCardModel(
  id: "b0000000-0000-4000-8000-000000000004",
  vertical: Vertical.goods,
  tier: Tier.b,
  title: "[FIXTURE] Samsung fridge, 320L",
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

/// A repository that answers from fixtures instead of the network, so the
/// screenshots are reproducible and the harness never depends on staging uptime.
class FixtureRepository extends BrowseRepository {
  FixtureRepository() : super(baseUrl: "fixture", anonKey: "fixture");

  @override
  Future<BrowseResult> browse(BrowseFilters f) async {
    final all = [flat, oneBed, fridge];
    final rows = f.vertical == null
        ? all
        : all.where((l) => l.vertical == f.vertical).toList();
    return BrowseResult(listings: rows, total: rows.length, configured: true);
  }

  @override
  Future<ListingCardModel?> byId(String id) async =>
      [flat, oneBed, fridge].where((l) => l.id == id).firstOrNull;

  @override
  Future<EvidenceSheet?> evidence(String referenceNo) async => EvidenceSheet(
        referenceNo: referenceNo,
        verifierName: "Hanna Tesfaye",
        performedAt: DateTime.parse("2026-12-07T05:37:28Z").toUtc(),
        expiresAt: DateTime.parse("2027-03-07T05:37:28Z").toUtc(),
        type: "condition_report",
        checklist: const [
          Finding("water", "pass", null),
          Finding("walls", "pass", null),
        ],
        limitations: const ["no structural survey"],
        reportUrl: null,
        costEtb: 750,
      );
}

// ── Harness ──

const Size phone = Size(412, 915);
const double dpr = 2.0;

void main() {
  setUpAll(() async {
    // TestWidgetsFlutterBinding must exist before FontLoader runs.
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadIconFont();
    await _loadLatinFont();
    await _loadEthiopicFont();
  });

  Future<void> shoot(
    WidgetTester tester,
    Widget app,
    String name, {
    Size size = phone,
    Future<void> Function()? interact,
  }) async {
    tester.view.physicalSize = size * dpr;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(captureWrapper(
      DefaultTextStyle.merge(
        // A FALLBACK, not a primary family: the primary must stay the platform
        // font so the Material icon font and the ± sign still resolve. Pointing
        // `fontFamily` at Noto instead turned every nav icon into a tofu box —
        // visible in the first good screenshot, and a real regression to avoid.
        style: const TextStyle(
          fontFamily: captureLatinFamily,
          fontFamilyFallback: [captureFontFamily],
        ),
        child: app,
      ),
    ));
    // NOT pumpAndSettle: Home and Browse show a CircularProgressIndicator while
    // the fixture repository resolves, and a spinner animates forever, so
    // pumpAndSettle never returns — the reason earlier runs hung for twenty
    // minutes and were killed mid-suite.
    await tester.pump(); // spinner
    await tester.pump(const Duration(milliseconds: 100)); // fixtures resolve
    await tester.pump(const Duration(milliseconds: 100)); // settled content

    // Anything the screen needs (switching tab, opening the evidence sheet) runs
    // HERE, on the widget that is about to be captured. Doing it before calling
    // shoot() did nothing: shoot pumps a fresh tree, which is why the first
    // "browse" screenshot came out byte-identical to home.
    if (interact != null) {
      await interact();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    final image = await captureToImage(tester);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory("docs/screenshots");
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File("docs/screenshots/$name.png")
        .writeAsBytesSync(bytes!.buffer.asUint8List());
  }

  Widget shell() {
    return MaterialApp(
      theme: wolloNetTheme(fontFamily: captureLatinFamily, fontFallback: const [captureFontFamily]),
      debugShowCheckedModeBanner: false,
      home: AppShell(
        repository: FixtureRepository(),
        outbox: Outbox(),
        clientIdFactory: () => "c-1",
      ),
    );
  }

  testWidgets("home", (tester) async {
    await shoot(tester, shell(), "01-home");
  });

  testWidgets("browse", (tester) async {
    await shoot(tester, shell(), "02-browse", interact: () async {
      await tester.tap(find.text("ፍለጋ"));
    });
  });

  testWidgets("sell", (tester) async {
    await shoot(
      tester,
      MaterialApp(
        theme: wolloNetTheme(fontFamily: captureLatinFamily, fontFallback: const [captureFontFamily]),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SellScreen(outbox: Outbox(), clientIdFactory: () => "c-1"),
        ),
      ),
      "03-sell",
    );
  });

  testWidgets("detail with evidence sheet", (tester) async {
    await shoot(
      tester,
      MaterialApp(
        theme: wolloNetTheme(fontFamily: captureLatinFamily, fontFallback: const [captureFontFamily]),
        debugShowCheckedModeBanner: false,
        home: ListingDetailScreen(repository: FixtureRepository(), listing: flat),
      ),
      "04-detail-evidence",
      size: const Size(412, 1500),
    );
  });

  testWidgets("detail unverified", (tester) async {
    await shoot(
      tester,
      MaterialApp(
        theme: wolloNetTheme(fontFamily: captureLatinFamily, fontFallback: const [captureFontFamily]),
        debugShowCheckedModeBanner: false,
        home: ListingDetailScreen(repository: FixtureRepository(), listing: fridge),
      ),
      "05-detail-unverified",
    );
  });

  testWidgets("profile", (tester) async {
    await shoot(tester, shell(), "06-profile", interact: () async {
      await tester.tap(find.text("መገለጫ"));
    });
  });
}

/// Flutter ships a supported way to capture the whole surface: wrap the app in a
/// RepaintBoundary with a key and ask it for an image. This replaces an earlier
/// tree-walking helper that returned a Widget rather than a RenderRepaintBoundary
/// and so could never have compiled.
final GlobalKey _captureKey = GlobalKey();

Widget captureWrapper(Widget app) => RepaintBoundary(key: _captureKey, child: app);

Future<ui.Image> captureToImage(WidgetTester tester) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return boundary.toImage(pixelRatio: dpr);
}

/// The family name the harness registers the Ethiopic font under, and the family
/// the theme is pointed at while capturing. Two names would be one name too many:
/// FontLoader registers a family, and a theme that does not ask for it renders
/// tofu — which is exactly what the first run produced.
const String captureFontFamily = "NotoEthiopic";
const String captureLatinFamily = "DejaVuSans";

Future<void> _loadIconFont() async {
  final f = File(
      "/home/user/.tooling/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf");
  if (!f.existsSync()) return;
  final loader = FontLoader("MaterialIcons")
    ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await loader.load();
}

Future<void> _loadLatinFont() async {
  for (final path in [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
  ]) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final loader = FontLoader(captureLatinFamily)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
    return;
  }
}

Future<void> _loadEthiopicFont() async {
  // The font is fetched by the setup script into .tooling; if it is absent the
  // harness still runs and the screenshots show tofu, which is honest about the
  // environment rather than silently showing boxes.
  final candidates = [
    "../.tooling/NotoSansEthiopic.ttf",
    "/home/user/.tooling/NotoSansEthiopic.ttf",
  ];
  for (final path in candidates) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final loader = FontLoader(captureFontFamily)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
    return;
  }
}
