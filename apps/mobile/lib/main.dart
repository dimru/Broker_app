// WolloNet mobile — entry point.
//
// Config comes from the build, not from a file checked into the repo:
//
//   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
//
// With neither set, the app runs fully: every screen renders, the seal logic is
// live, and the browse surfaces show an honest "not configured" state instead of
// crashing or showing fixtures. That is deliberate — a build that only works with
// keys is a build nobody can review.

import "package:flutter/material.dart";

import "dart:math";

import "core/listing/browse_repository.dart";
import "core/outbox/outbox.dart";
import "ui/app_shell.dart";
import "ui/theme.dart";

const String supabaseUrl = String.fromEnvironment("SUPABASE_URL");
const String supabaseAnonKey = String.fromEnvironment("SUPABASE_ANON_KEY");

void main() {
  runApp(const WolloNetApp());
}

class WolloNetApp extends StatelessWidget {
  const WolloNetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "WolloNet",
      debugShowCheckedModeBanner: false,
      theme: wolloNetTheme(),
      home: const _Entry(),
    );
  }
}

class _Entry extends StatefulWidget {
  const _Entry();

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> {
  late final BrowseRepository _repository = BrowseRepository(
    baseUrl: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  /// In-memory for now. Drift/SQLite lands next; the state machine is the same
  /// either way, which is why it was built and tested separately.
  late final Outbox _outbox = Outbox();

  @override
  Widget build(BuildContext context) {
    return AppShell(
      repository: _repository,
      outbox: _outbox,
      clientIdFactory: _uuidV4,
    );
  }
}

/// A v4 UUID without a dependency: 122 random bits from Random.secure(), with the
/// version and variant nibbles set. Collisions are not a concern at this scale,
/// and the id's real job is idempotency, not unguessability.
String _uuidV4() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, "0")).join();
  return "${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-"
      "${hex.substring(16, 20)}-${hex.substring(20)}";
}
