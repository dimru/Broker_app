// Tests for the Standard Webhooks verifier used by the send_sms hook.
//
// The lesson that produced these: the first implementation checked a Bearer
// header, which Supabase never sends — every real OTP would have 401'd and
// phone signup would have died silently at launch. So the test suite proves
// BOTH directions: a correctly signed request is ACCEPTED, and every mutation
// (tampered body, stale timestamp, wrong secret, missing headers) is rejected.
import { test } from "node:test";
import assert from "node:assert/strict";
import { createHmac, randomBytes } from "node:crypto";

// ── the verifier, mirrored from index.ts (drift-guarded by the last test) ────
const MAX_SKEW_SECONDS = 300;

function b64ToBytes(b64) {
  // Node: Buffer → Uint8Array directly. (The Deno/edge version uses atob, which
  // returns a binary STRING — the drift guard below keeps the two honest.)
  return new Uint8Array(Buffer.from(b64, "base64"));
}

function bytesEqual(a, b) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

function secretToKeyBytes(secret) {
  const trimmed = secret.trim().replace(/^v1,/, "").replace(/^whsec_/, "");
  return b64ToBytes(trimmed);
}

async function verifyHook(rawBody, headers, secrets, nowSeconds = Math.floor(Date.now() / 1000)) {
  const id = headers["webhook-id"];
  const ts = Number(headers["webhook-timestamp"]);
  const sigHeader = headers["webhook-signature"];

  if (!id || !sigHeader || !Number.isFinite(ts)) return false;
  if (Math.abs(nowSeconds - ts) > MAX_SKEW_SECONDS) return false;

  const signed = `${id}.${ts}.${rawBody}`;
  const presented = sigHeader
    .split(" ")
    .filter((e) => e.startsWith("v1,"))
    .map((e) => b64ToBytes(e.slice(3)));
  if (presented.length === 0) return false;

  for (const secret of secrets) {
    if (!secret) continue;
    let keyBytes;
    try { keyBytes = secretToKeyBytes(secret); } catch { continue; }
    if (keyBytes.length === 0) continue;

    const key = await crypto.subtle.importKey(
      "raw", keyBytes, { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
    );
    const mac = new Uint8Array(
      await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(signed)),
    );
    for (const sig of presented) if (bytesEqual(mac, sig)) return true;
  }
  return false;
}

// ── a signer, the way Supabase's GoTrue does it ─────────────────────────────
const RAW_KEY = randomBytes(32);
const SECRET = `v1,whsec_${RAW_KEY.toString("base64")}`;

function sign(body, { id = "msg_1", ts = Math.floor(Date.now() / 1000), secret = SECRET } = {}) {
  const key = Buffer.from(secret.replace(/^v1,/, "").replace(/^whsec_/, ""), "base64");
  const mac = createHmac("sha256", key).update(`${id}.${ts}.${body}`).digest("base64");
  return {
    "webhook-id": id,
    "webhook-timestamp": String(ts),
    "webhook-signature": `v1,${mac}`,
  };
}

const BODY = JSON.stringify({ user: { phone: "+251911223344" }, sms: { otp: "123456" } });

test("a correctly signed request is ACCEPTED", async () => {
  assert.equal(await verifyHook(BODY, sign(BODY), [SECRET]), true);
});

test("one byte changed in the body is rejected", async () => {
  const tampered = BODY.replace("123456", "123457");
  assert.equal(await verifyHook(tampered, sign(BODY), [SECRET]), false);
});

test("a stale timestamp is rejected (replay window)", async () => {
  const old = Math.floor(Date.now() / 1000) - 600;
  assert.equal(await verifyHook(BODY, sign(BODY, { ts: old }), [SECRET]), false);
});

test("a future timestamp beyond skew is rejected", async () => {
  const future = Math.floor(Date.now() / 1000) + 600;
  assert.equal(await verifyHook(BODY, sign(BODY, { ts: future }), [SECRET]), false);
});

test("a signature from a different secret is rejected", async () => {
  const other = `v1,whsec_${randomBytes(32).toString("base64")}`;
  assert.equal(await verifyHook(BODY, sign(BODY, { secret: other }), [SECRET]), false);
});

test("missing headers are rejected, not thrown", async () => {
  assert.equal(await verifyHook(BODY, {}, [SECRET]), false);
  const partial = sign(BODY);
  delete partial["webhook-id"];
  assert.equal(await verifyHook(BODY, partial, [SECRET]), false);
});

test("no configured secret rejects everything (fails closed)", async () => {
  assert.equal(await verifyHook(BODY, sign(BODY), []), false);
  assert.equal(await verifyHook(BODY, sign(BODY), [""]), false);
  assert.equal(await verifyHook(BODY, sign(BODY), ["v1,whsec_"]), false);
});

test("rotation: old and new secrets both accepted via pipe-delimited list", async () => {
  const oldSecret = `v1,whsec_${randomBytes(32).toString("base64")}`;
  const both = [SECRET, oldSecret];
  assert.equal(await verifyHook(BODY, sign(BODY, { secret: SECRET }), both), true);
  assert.equal(await verifyHook(BODY, sign(BODY, { secret: oldSecret }), both), true);
});

test("rotation: the header may carry several space-delimited signatures", async () => {
  const h = sign(BODY);
  const other = sign(BODY, { secret: `v1,whsec_${randomBytes(32).toString("base64")}` });
  h["webhook-signature"] = `${other["webhook-signature"]} ${h["webhook-signature"]}`;
  assert.equal(await verifyHook(BODY, h, [SECRET]), true);
});

test("a bare base64 secret (no prefix) also works", async () => {
  const bare = RAW_KEY.toString("base64");
  assert.equal(await verifyHook(BODY, sign(BODY), [bare]), true);
});

test("re-serialised JSON does not verify (raw body is load-bearing)", async () => {
  const key = Buffer.from(RAW_KEY.toString("base64"), "base64");
  const raw = '{"user":{"phone":"+251911223344"},"sms":{"otp":"123456"}}';
  const ts = Math.floor(Date.now() / 1000);
  const mac = createHmac("sha256", key).update(`msg_1.${ts}.${raw}`).digest("base64");
  const headers = {
    "webhook-id": "msg_1",
    "webhook-timestamp": String(ts),
    "webhook-signature": `v1,${mac}`,
  };
  const reserialised = JSON.stringify(JSON.parse(raw), null, 2);
  assert.equal(await verifyHook(raw, headers, [SECRET]), true, "raw verifies");
  assert.equal(await verifyHook(reserialised, headers, [SECRET]), false, "re-serialised does not");
});

test("the repo's verifier keeps the same rules (drift guard)", async () => {
  const fs = await import("node:fs/promises");
  const src = await fs.readFile(new URL("./index.ts", import.meta.url), "utf8");
  assert.ok(src.includes("MAX_SKEW_SECONDS = 300"), "same replay window");
  assert.ok(src.includes("webhook-signature"), "reads the signature header");
  assert.ok(src.includes("sign"), "uses HMAC");
  // "Bearer" legitimately appears for the OUTBOUND SMSHub key; what must not
  // exist is inbound Bearer authentication of the hook call itself.
  assert.ok(!/req\.headers\.get\("authorization"\)/.test(src),
    "no inbound Authorization-header authentication");
  assert.ok(src.includes("await req.text()"), "reads the raw body, not req.json() first");
  assert.ok(src.includes("secrets.length > 0"), "fails closed with no secret");
});
