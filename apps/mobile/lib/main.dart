// The shell.
//
// Before this file the app was a core with no surface: the badge rule, the outbox,
// the money format and the tokens all existed and were tested, and nothing drew a
// pixel. This is the first screen — browse — and it is deliberately the only one
// for now. Search, the sell form and the seller's own listings come next, each with
// the same rule: say what is real and do not pretend a stub is a feature.

import 'package:flutter/material.dart';

import 'ui/browse_screen.dart';
import 'ui/theme.dart';

void main() {
  runApp(const WolloNetApp());
}

class WolloNetApp extends StatelessWidget {
  const WolloNetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WolloNet',
      debugShowCheckedModeBanner: false,
      theme: wollonetTheme(),
      home: const BrowseScreen(),
    );
  }
}
