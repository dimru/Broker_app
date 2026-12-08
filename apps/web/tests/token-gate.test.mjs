// Tests for the token gate itself.
//
// A gate that reports "green is badge-only" while permitting green outside a badge
// is worse than no gate: it converts an unchecked rule into a false claim. That is
// exactly what happened here — the check matched the green hex and the token NAME
// but never `var(--verified-green)`, so every rule in the stylesheet could use the
// token freely. Found by adding such a rule and watching the gate pass it.
//
// These tests run the real script against fixture CSS and assert on its exit code,
// so they fail if the gate ever loosens again.

import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, writeFileSync, mkdirSync, rmSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { tmpdir } from "node:os";

const ROOT = dirname(dirname(dirname(fileURLToPath(import.meta.url))));

/** Build a throwaway tree with one stylesheet and run the gate over it. */
function runGate(css) {
  const dir = mkdtempSync(join(tmpdir(), "tokgate-"));
  try {
    mkdirSync(join(dir, "packages/tokens"), { recursive: true });
    mkdirSync(join(dir, "apps/web/src/app"), { recursive: true });
    // Minimal token file: the gate only needs the green and the tibeb yarns.
    writeFileSync(
      join(dir, "packages/tokens/tokens.json"),
      JSON.stringify({ colors: { verified: { green: "#0e7c57" }, tibeb: { a: "#8c3b2a" } } }),
    );
    writeFileSync(join(dir, "apps/web/src/app/globals.css"), css);
    // Copy the script so its ROOT resolves inside the fixture tree.
    mkdirSync(join(dir, "scripts"), { recursive: true });
    writeFileSync(join(dir, "scripts/gate.mjs"), "");
    const res = spawnSync(
      process.execPath,
      [join(ROOT, "scripts/check-web-tokens.mjs")],
      { env: { ...process.env, TOKEN_GATE_ROOT: dir }, encoding: "utf8" },
    );
    return { code: res.status, out: (res.stdout ?? "") + (res.stderr ?? "") };
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

test("green hex outside a badge fails", () => {
  const r = runGate(`.thing { color: #0e7c57; }`);
  assert.equal(r.code, 1);
});

test("var(--verified-green) outside a badge fails — the case the old gate missed", () => {
  // This is the regression: the hex check alone let the token be used freely.
  const r = runGate(`.status-active { color: var(--verified-green); }`);
  assert.equal(r.code, 1);
});

test("a shared rule cannot smuggle green via a second selector", () => {
  const r = runGate(`.badge-verified, .anything-else { color: var(--verified-green); }`);
  assert.equal(r.code, 1);
});
