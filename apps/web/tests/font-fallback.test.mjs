// A mixed-script run — "12,000 ብር" inside an English line — is the normal case in
// this product, not an edge case. It renders as tofu unless the Latin stack falls
// through to a face that has Ethiopic glyphs, because Inter's @font-face is
// subset with a unicode-range that excludes U+1200–1399.
//
// This has now broken twice: once by forcing the Ethiopic text to Inter directly,
// once by dropping Noto from the Latin fallback stack. Both looked fine in code.
// So: assert the fallback, and assert the shipped faces actually cover what the
// UI renders.

import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const css = readFileSync(join(here, "..", "src", "app", "globals.css"), "utf8");

test("the Latin stack falls through to an Ethiopic face", () => {
  const m = css.match(/--font-latin:\s*([^;]+);/);
  assert.ok(m, "--font-latin must be defined");
  assert.match(
    m[1],
    /Noto Sans Ethiopic/,
    "the Latin stack must include an Ethiopic face, or mixed runs like “12,000 ብር” render as tofu",
  );
});

test("the Ethiopic stack is the body default", () => {
  const body = css.match(/body\s*\{[^}]*\}/s)?.[0] ?? "";
  assert.match(body, /font-family:\s*var\(--font-ethiopic\)/, "Amharic is the source locale");
});

test("the Inter faces are subset to Latin, with the Ethiopic block excluded", () => {
  // If someone re-subset Inter to include Ethiopic, the comment above stops being
  // true — and worse, they may have shipped a much larger font without noticing.
  const interFaces = [...css.matchAll(/font-family:\s*"Inter";[\s\S]*?\}/g)].map((m) => m[0]);
  assert.ok(interFaces.length >= 2, "expected Inter regular + semibold");
  for (const face of interFaces) {
    const range = face.match(/unicode-range:\s*([^;]+);/)?.[1] ?? "";
    assert.ok(range.length > 0, "each Inter face must declare a unicode-range");
    assert.ok(
      !/U\+1200-1399/i.test(range),
      "Inter must not claim the Ethiopic block — it has no Ethiopic glyphs, and claiming it would shadow Noto",
    );
  }
});

test("the Ethiopic faces DO claim the Ethiopic block", () => {
  const faces = [...css.matchAll(/font-family:\s*"Noto Sans Ethiopic";[\s\S]*?\}/g)].map((m) => m[0]);
  assert.ok(faces.length >= 2, "expected Noto regular + semibold");
  for (const face of faces) {
    assert.match(
      face.match(/unicode-range:\s*([^;]+);/)?.[1] ?? "",
      /U\+1200-1399/i,
      "the Ethiopic face must claim U+1200-1399, or it will never be selected for Amharic",
    );
  }
});
