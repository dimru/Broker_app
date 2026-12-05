#!/usr/bin/env node
// Hard gate (§5.2): verified.green is reserved for verification. Using green for a
// success toast must be impossible, not merely discouraged. Run in CI on every PR.
import { readFileSync } from "node:fs";

const t = JSON.parse(readFileSync(new URL("../packages/tokens/tokens.json", import.meta.url)));
const errors = [];
const VERIFIED = "#0e7c57";

const walk = (obj, path = []) => {
  for (const [k, v] of Object.entries(obj)) {
    const p = [...path, k];
    const key = p.join(".");
    if (typeof v === "string" && v.startsWith("#")) {
      const hex = v.toLowerCase();
      // 1 · nothing outside verified.* may use the verified hex
      if (hex === VERIFIED && !key.startsWith("colors.verified.")) {
        errors.push(`${key} reuses verified.green (${v}) — green means exactly one thing`);
      }
      // 2 · no generic success/green token families may exist at all
      if (/(success|positive)/i.test(key)) {
        errors.push(`${key} — generic success tokens are forbidden; use ink/neutral, or the VerifiedBadge only`);
      }
      if (/green/i.test(key) && !key.startsWith("colors.verified.")) {
        errors.push(`${key} — a second green is a second meaning`);
      }
    }
    if (v && typeof v === "object" && !Array.isArray(v)) walk(v, p);
  }
};
walk(t);

// 3 · the reserved token must exist with the approved value
if (t.colors?.verified?.green?.toLowerCase() !== VERIFIED) {
  errors.push("colors.verified.green must exist and equal the approved baseline #0E7C57");
}

if (errors.length) {
  console.error("✗ token semantics violated:\n" + errors.map((e) => "  · " + e).join("\n"));
  process.exit(1);
}
console.log("✓ token semantics: verified.green is reserved and unique");
