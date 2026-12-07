#!/usr/bin/env node
// Web-side twin of check-token-semantics.mjs.
//
// The token gate protects tokens.json; this protects the stylesheets that consume
// it. Two failures it exists to catch:
//
//   1. a hex colour in CSS that is not a token value  → a hand-picked colour
//   2. verified green used outside .badge-verified    → green meaning two things
//
// Deliberately simple: this reads CSS as text. It is a tripwire for careless
// edits, not a parser, and it fails closed on ambiguity.

import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

// fileURLToPath, not .pathname: this repo lives under a "{BRAND}-os" directory
// and import.meta.url percent-encodes the braces.
const ROOT = dirname(dirname(fileURLToPath(import.meta.url)));
const TOKENS = JSON.parse(readFileSync(join(ROOT, "packages/tokens/tokens.json"), "utf8"));

/** Every hex value that appears anywhere in tokens.json. */
function collectHexes(node, out = new Set()) {
  if (typeof node === "string" && /^#[0-9a-fA-F]{3,8}$/.test(node)) out.add(node.toLowerCase());
  else if (node && typeof node === "object") for (const v of Object.values(node)) collectHexes(v, out);
  return out;
}

const TOKEN_HEXES = collectHexes(TOKENS);
const VERIFIED = TOKENS.colors.verified.green.toLowerCase();

function* cssFiles(dir) {
  for (const name of readdirSync(dir)) {
    if (name === "node_modules" || name === ".next") continue;
    const p = join(dir, name);
    const st = statSync(p);
    if (st.isDirectory()) yield* cssFiles(p);
    else if (name.endsWith(".css")) yield p;
  }
}

const errors = [];
let checked = 0;

for (const file of cssFiles(join(ROOT, "apps"))) {
  const css = readFileSync(file, "utf8");
  const rel = file.slice(ROOT.length);
  checked++;

  for (const m of css.matchAll(/#[0-9a-fA-F]{3,8}\b/g)) {
    const hex = m[0].toLowerCase();
    if (TOKEN_HEXES.has(hex)) continue;
    errors.push(`${rel}: ${m[0]} is not a design token. Add it to tokens.json or use an existing token.`);
  }

  // Green may appear only inside a .badge-verified rule.
  const lines = css.split("\n");
  let selector = null;
  let depth = 0;
  for (const line of lines) {
    const open = line.indexOf("{");
    const close = line.indexOf("}");
    if (open !== -1) {
      const sel = line.slice(0, open).trim();
      if (sel) selector = sel;
      depth++;
    }
    if (line.toLowerCase().includes(VERIFIED) && !(selector ?? "").includes(".badge-verified")) {
      // Allow the :root custom-property definition, which is the token itself.
      const isTokenDecl = /--verified-green\s*:/.test(line);
      if (!isTokenDecl) {
        errors.push(`${rel}: verified green used in "${selector ?? "?"}" — only .badge-verified may use it`);
      }
    }
    if (close !== -1) {
      depth = Math.max(0, depth - 1);
      if (depth === 0) selector = null;
    }
  }
}

const totalHex = [...TOKEN_HEXES].length;
if (errors.length) {
  console.error("✗ web token semantics violated:\n" + errors.map((e) => "  · " + e).join("\n"));
  process.exit(1);
}
console.log(`✓ web token semantics: ${checked} stylesheet(s) use only the ${totalHex} token colours; green is badge-only`);
