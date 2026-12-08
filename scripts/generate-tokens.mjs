#!/usr/bin/env node
// Token → target generation (§5.2). One source (packages/tokens/tokens.json),
// two targets, neither hand-edited:
//   - packages/config/tailwind-preset.ts   (web)
//   - apps/mobile/lib/core/theme/tokens.dart (Flutter)
// Usage: node scripts/generate-tokens.mjs [--check]
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

// NB: the repo folder is literally named "{BRAND}-os", and new URL("..") would
// percent-encode the braces — resolve through the filesystem path instead.
const root = dirname(dirname(fileURLToPath(import.meta.url))) + "/";
const tokens = JSON.parse(readFileSync(root + "packages/tokens/tokens.json", "utf8"));
const check = process.argv.includes("--check");

const BANNER = "GENERATED from packages/tokens/tokens.json — do not hand-edit.";

// ── Tailwind preset ─────────────────────────────────────────────────────────
const tw = `// ${BANNER}
// Regenerate: node scripts/generate-tokens.mjs

const tokens = ${JSON.stringify(tokens, null, 2)} as const;

export default {
  theme: {
    extend: {
      colors: {
        brand: { DEFAULT: tokens.colors.brand.primary, dark: tokens.colors.brand.primaryDark },
        accent: { amber: tokens.colors.accent.amber },
        verified: { green: tokens.colors.verified.green },
        warning: { text: tokens.colors.warning.amber.text },
        danger: { red: tokens.colors.danger.red },
        unverified: { grey: tokens.colors.unverified.grey },
        ink: tokens.colors.ink,
        surface: tokens.colors.surface,
        border: tokens.colors.border,
      },
      spacing: Object.fromEntries(tokens.space.map((v: number) => [String(v), \`\${v}px\`])),
      borderRadius: tokens.radius,
      fontSize: Object.fromEntries(
        Object.entries(tokens.type).map(([k, v]: [string, any]) => [k, [\`\${v.size}px\`, { lineHeight: String(v.lh), fontWeight: String(v.weight) }]])
      ),
      transitionDuration: tokens.motion as any,
    },
  },
  plugins: [],
};
`;

// ── Flutter tokens ──────────────────────────────────────────────────────────
const dartColor = (hex) => `Color(0xFF${hex.replace("#", "").toUpperCase()})`;
const dart = `// ${BANNER}
// Regenerate: node scripts/generate-tokens.mjs
import 'package:flutter/widgets.dart';

@immutable
class WolloNetTokens {
  const WolloNetTokens._();

  // Reserved: verified green is the badge and nothing else.
  static const Color verifiedGreen = ${dartColor(tokens.colors.verified.green)};
  static const Color unverifiedGrey = ${dartColor(tokens.colors.unverified.grey)};
  static const Color brandPrimary = ${dartColor(tokens.colors.brand.primary)};
  static const Color brandPrimaryDark = ${dartColor(tokens.colors.brand.primaryDark)};
  static const Color accentAmber = ${dartColor(tokens.colors.accent.amber)};
  static const Color warningText = ${dartColor(tokens.colors.warning.amber.text)};
  static const Color dangerRed = ${dartColor(tokens.colors.danger.red)};
  static const Color ink900 = ${dartColor(tokens.colors.ink["900"])};
  static const Color ink600 = ${dartColor(tokens.colors.ink["600"])};
  static const Color ink400 = ${dartColor(tokens.colors.ink["400"])};
  static const Color surface0 = ${dartColor(tokens.colors.surface["0"])};
  static const Color surface50 = ${dartColor(tokens.colors.surface["50"])};
  static const Color border200 = ${dartColor(tokens.colors.border["200"])};

  // The tibeb yarns. Same closed, decoration-only set as the web: they may appear
  // on the woven chrome and nowhere else. Kept in parity here so the phone's header
  // band is the same cloth as the site's, not a look-alike.
  static const Color tibebRed = ${dartColor(tokens.colors.tibeb.red)};
  static const Color tibebIndigo = ${dartColor(tokens.colors.tibeb.indigo)};
  static const Color tibebCream = ${dartColor(tokens.colors.tibeb.cream)};

  static const List<double> space = <double>[${tokens.space.join(", ")}];

  // The same scale as named constants. Indexing a list is not a constant
  // expression in Dart, so \`const EdgeInsets.all(WolloNetTokens.space[4])\` does
  // not compile — and dropping const from every widget to work around that costs
  // the whole tree its const-ness. Generated, like everything else in this file.
${tokens.space.map((v, i) => `  static const double space${i} = ${v};`).join("\n")}
  static const double radiusChip = ${tokens.radius.chip};
  static const double radiusCard = ${tokens.radius.card};
  static const double radiusSheet = ${tokens.radius.sheet};
  static const double radiusPill = ${tokens.radius.pill};

  static const double bodySize = ${tokens.type.body.size};
  static const double bodySmallSize = ${tokens.type.bodyS.size};
  static const double priceSize = ${tokens.type.price.size};
  static const double badgeSize = ${tokens.type.badge.size};
  static const double h1Size = ${tokens.type.h1.size};
  static const double h2Size = ${tokens.type.h2.size};
  static const double displaySize = ${tokens.type.display.size};

  static const double bodyLineHeight = ${tokens.type.body.lh};
  static const double badgeTracking = ${parseFloat(tokens.type.badge.tracking)}; // em

  // Ethiopic script needs more size and leading than Latin at the same nominal size.
  static const double ethiopicSizeDelta = ${tokens.ethiopicOverrides.sizeDelta};
  static const double ethiopicLineHeightDelta = ${tokens.ethiopicOverrides.lineHeightDelta};

  static const double touchMinTarget = ${tokens.touch.minTarget};
  static const double touchMinGap = ${tokens.touch.minGap};

  static const Duration microMs = Duration(milliseconds: ${tokens.motion.micro});
  static const Duration transitionMs = Duration(milliseconds: ${tokens.motion.transition});
  static const Duration sheetMs = Duration(milliseconds: ${tokens.motion.sheet});
  static const Cubic easing = Cubic(0.2, 0, 0, 1);
}
`;

const targets = [
  [root + "packages/config/tailwind-preset.ts", tw],
  [root + "apps/mobile/lib/core/theme/tokens.dart", dart],
];

let failed = false;
for (const [path, content] of targets) {
  if (check) {
    let existing = "";
    try { existing = readFileSync(path, "utf8"); } catch { /* missing */ }
    if (existing !== content) { console.error(`✗ ${path} is out of date — run generate-tokens`); failed = true; }
  } else {
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, content);
    console.log(`✓ ${path}`);
  }
}
if (check && !failed) console.log("✓ generated token targets are in sync");
process.exit(failed ? 1 : 0);
