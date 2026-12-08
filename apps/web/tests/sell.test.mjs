// Tests for the write path's error handling.
//
// These cannot test the network call (that needs a real session, which staging
// cannot currently mint — see docs/gate-3-deploy.md). What they DO test is the part
// that decides what the seller is told, which is where a write surface usually
// starts lying: reporting a refusal as success, or replacing a real error with
// something reassuring and useless.

import { test } from "node:test";
import assert from "node:assert/strict";
import { explainWriteError } from "../src/lib/write-errors.mjs";

test("an RLS refusal is translated into something a seller can act on", () => {
  // 42501 is what listings_owner_insert raises when owner_id <> auth.uid().
  const msg = explainWriteError({ code: "42501", message: "new row violates row-level security policy" });
  assert.ok(!msg.includes("row-level security"), "must not leak Postgres wording to a seller");
  assert.match(msg, /sign in again/i);
});

test("a check-constraint violation names the field a seller can fix", () => {
  const msg = explainWriteError({ code: "23514", message: "new row violates check constraint" });
  assert.match(msg, /price|lease/i);
});

test("a missing profile is not silently swallowed", () => {
  // 23503 is the FK to public.users — an auth user with no profile row.
  assert.match(explainWriteError({ code: "23503", message: "violates foreign key" }), /profile/i);
});

test("a stale session is distinguished from a permission refusal", () => {
  assert.match(explainWriteError({ code: "PGRST301", message: "JWT expired" }), /session/i);
  assert.match(explainWriteError({ code: "401", message: "Unauthorized" }), /session/i);
});

test("an unrecognised error is passed through, never replaced by a cheerful lie", () => {
  const original = "canceling statement due to statement timeout";
  assert.equal(explainWriteError({ code: "57014", message: original }), original);
});

test("an error object with no code and no message still yields a sentence", () => {
  const msg = explainWriteError({});
  assert.equal(typeof msg, "string");
  assert.ok(msg.length > 0);
});
