// The smoke has now disappeared twice, both times silently.
//
// 1. First version: ink-tinted puffs at 0.11 alpha on a white plate. Correct
//    colours, correct opacity, zero visible pixels.
// 2. This one: the gradient stops were painted with `stopColor="var(--surface-0)"`
//    — a var() inside an SVG PRESENTATION ATTRIBUTE. Chromium resolves that;
//    Safari does not. There the attribute is invalid, the stop falls back to
//    BLACK, the smoke matches the near-black plate, and the plate looks empty on
//    every iPhone. Every screenshot I took was Chromium, so it looked fine.
//
// Neither failure could be caught by looking at the component in isolation, and
// both were invisible to the token gate. So assert the property that matters:
// no paint that depends on a CSS variable is allowed to travel as an attribute.
// `var()` is only reliably substituted inside a style declaration.

import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(here, "..", "src", "components", "Smoke.tsx"), "utf8");

/** Strip comments — this file's own explanation quotes the banned pattern. */
const code = src.replace(/\/\*[\s\S]*?\*\//g, "").replace(/\/\/.*$/gm, "");

test("no SVG attribute carries a var()", () => {
  // e.g. stopColor="var(--surface-0)" or fill="var(--x)" — the Safari bug.
  const offenders = [...code.matchAll(/(\w+)="([^"]*var\([^"]*)"/g)].map((m) => `${m[1]}="${m[2]}"`);
  assert.deepEqual(
    offenders,
    [],
    `a var() inside an SVG presentation attribute is dropped by Safari, not resolved:\n  ${offenders.join("\n  ")}`,
  );
});

test("the gradient stops are painted through style", () => {
  const stops = [...code.matchAll(/<stop\b[^>]*>/g)].map((m) => m[0]);
  assert.ok(stops.length >= 9, `expected the nine gradient stops, found ${stops.length}`);
  for (const stop of stops) {
    assert.match(
      stop,
      /style=\{\{/,
      `every <stop> must paint through style={{...}}; this one does not:\n  ${stop}`,
    );
    assert.match(stop, /stopColor:\s*"var\(--/, `this stop does not name a token colour:\n  ${stop}`);
  }
});

test("the smoke tints are light — the plate underneath is dark", () => {
  // surface-0 (near-white) or accent-amber (warm light). An ink-tinted puff on
  // the dusk plate is the original invisible version, and would pass every other
  // assertion here.
  const tints = [...code.matchAll(/stopColor:\s*"var\((--[\w-]+)\)"/g)].map((m) => m[1]);
  assert.ok(tints.length >= 9);
  for (const tint of tints) {
    assert.ok(
      tint === "--surface-0" || tint === "--accent-amber",
      `${tint} is not a light tint; smoke must be lighter than the plate it sits on`,
    );
  }
});

test("the smoke is decoration and never reaches the accessibility tree", () => {
  assert.match(code, /aria-hidden="true"/, "the smoke is atmosphere, not content");
  assert.match(code, /focusable="false"/, "a decorative SVG must not take focus");
});
