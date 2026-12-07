// The issue page tells an ops user exactly what the database will do. That table is
// a promise, and a promise that drifts from the RPC is worse than no table at all.
//
// This test reads both files as text and cross-checks them. It is deliberately
// crude — no renderer, no dependency — because its only job is: every error code
// the page advertises must actually be raised by issue_verification().

import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const page = readFileSync(join(here, "..", "src", "app", "issue", "page.tsx"), "utf8");

// The RPC lives at the newest migration that defines it.
const migration = readFileSync(
  join(here, "..", "..", "..", "supabase", "migrations", "20261205001100_verifier_must_be_named.sql"),
  "utf8",
);

test("every error code the page promises is raised by the RPC", () => {
  // codes as rendered in the page's table: `22023 invalid_argument`, `42501 not_staff`, …
  const advertised = new Set([...page.matchAll(/\b(\d{5})\b/g)].map((m) => m[1]));
  // the page currently advertises four distinct codes; the point is that it advertises
  // something and that all of it is true, not that it advertises a particular count
  assert.ok(advertised.size >= 4, `expected the page to advertise several codes, saw ${[...advertised]}`);

  const raised = new Set([...migration.matchAll(/errcode = '(\d{5})'/g)].map((m) => m[1]));

  for (const code of advertised) {
    assert.ok(raised.has(code), `the page promises ${code}, but the RPC never raises it`);
  }
});

test("the page does not claim a nameless verifier will be accepted", () => {
  // this row was added when the guard was; if someone deletes the guard, the page
  // must stop claiming it
  const guardExists = /has no name on file/.test(migration);
  const pageSaysSo = /Verifier has no name on file/.test(page);
  assert.equal(
    pageSaysSo,
    guardExists,
    guardExists
      ? "the RPC guards nameless verifiers but the page does not say so"
      : "the page claims a nameless-verifier refusal the RPC does not perform",
  );
});
