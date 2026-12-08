#!/usr/bin/env node
// Web-side twin of check-token-semantics.mjs.
//
// The token gate protects tokens.json; this protects the stylesheets that consume
// it. Three failures it exists to catch:
//
//   1. a hex colour in CSS that is not a token value  → a hand-picked colour
//   2. verified green used outside .seal--verified    → green meaning two things
//   3. a tibeb yarn colour used outside a tibeb rule  → decoration competing with
//      state. The textile palette is deliberately closed and must stay decorative.
//
// Deliberately simple: this reads CSS as text. It is a tripwire for careless
// edits, not a parser, and it fails closed on ambiguity.

import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

// fileURLToPath, not .pathname: this repo lives under a "{BRAND}-os" directory
// and import.meta.url percent-encodes the braces.
const ROOT = process.env.TOKEN_GATE_ROOT ?? dirname(dirname(fileURLToPath(import.meta.url)));
const TOKENS = JSON.parse(readFileSync(join(ROOT, "packages/tokens/tokens.json"), "utf8"));

/** Every hex value that appears anywhere in tokens.json. */
function collectHexes(node, out = new Set()) {
  if (typeof node === "string" && /^#[0-9a-fA-F]{3,8}$/.test(node)) out.add(node.toLowerCase());
  else if (node && typeof node === "object") for (const v of Object.values(node)) collectHexes(v, out);
  return out;
}

const TOKEN_HEXES = collectHexes(TOKENS);
const VERIFIED = TOKENS.colors.verified.green.toLowerCase();

// The rule is about where green is USED, so it must match the var() reference as
// well as the raw hex. Until 2026-12-08 it only matched the hex, which meant a rule
// could write `color: var(--verified-green)` outside a badge and the gate would
// still print "green is badge-only" — a check whose own summary was false. Found by
// adding exactly such a rule (a status pill) and watching the gate pass it.
const VERIFIED_REFS = [VERIFIED, "var(--verified-green)", "--verified-green"];

// Textile yarns are decoration-only. They may appear solely in selectors that name
// the tibeb, so a red or indigo stripe can never sit next to a trust signal and
// start to look like it means something.
const TIBEB_HEXES = new Set(Object.values(TOKENS.colors.tibeb ?? {}).map((h) => h.toLowerCase()));
const isTibebSelector = (sel) => /tibeb/i.test(sel ?? "");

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
    if (!TOKEN_HEXES.has(hex)) {
      errors.push(`${rel}: ${m[0]} is not a design token. Add it to tokens.json or use an existing token.`);
    }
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
    const lower = line.toLowerCase();
    const mentionsGreen = VERIFIED_REFS.some((r) => lower.includes(r));
    // A selector may name several things: `.status-active` is not a badge rule, and
    // neither is `.badge-verified, .status-active`. Require EVERY comma-part of the
    // selector to be a badge rule, so a shared rule cannot smuggle green past.
    // Green means ONE thing: trust that has been verified. The selectors allowed to
    // carry it are the ones that render a verification signal, named explicitly so
    // the set cannot grow by accident:
    //   seal / badge       the mark itself and its parts
    //   check-glyph--pass  a passed checklist item on the evidence sheet
    // Anything else — notably a listing STATUS, which can be active and unverified —
    // must not be green, because that would lend a green listing the badge's meaning.
    const GREEN_ALLOWED = [".badge-verified", ".seal", ".check-glyph--pass"];
    const selectorIsBadge = (selector ?? "")
      .split(",")
      .filter(Boolean)
      .every((part) => GREEN_ALLOWED.some((allowed) => part.includes(allowed)));
    if (mentionsGreen && !selectorIsBadge) {
      // Allow the :root custom-property definition, which is the token itself.
      const isTokenDecl = /--verified-green\s*:/.test(line);
      if (!isTokenDecl) {
        errors.push(`${rel}: verified green used in "${selector ?? "?"}" — only .badge-verified may use it`);
      }
    }
    // 3 · a yarn colour may only be used inside a tibeb rule.
    //     Declaring the custom property in :root is DEFINITION, not use — the same
    //     carve-out the verified green gets for its own --verified-green line.
    const isYarnDecl = /--tibeb-[a-z]+\s*:/.test(line);
    for (const hex of TIBEB_HEXES) {
      if (line.toLowerCase().includes(hex) && !isTibebSelector(selector) && !isYarnDecl) {
        errors.push(
          `${rel}: tibeb yarn ${hex} used in "${selector ?? "?"}" — textile colour is decoration only and may not sit beside state, money or trust`,
        );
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
console.log(
  `✓ web token semantics: ${checked} stylesheet(s) use only the ${totalHex} token colours; ` +
    `green is badge-only; ${TIBEB_HEXES.size} tibeb yarns are decoration-only`,
);
