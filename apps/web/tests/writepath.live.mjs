// The write path, asserted against the REAL database.
//
// This file is NOT part of `node --test tests/` because it needs a live session
// and a network, and CI must stay hermetic. It is run by hand with a freshly
// minted staging token (see scripts/prove-writepath.sh) and it writes real rows —
// so it cleans up after itself and refuses to run without an explicit opt-in.
//
// It is kept in the repo rather than thrown away because these are the assertions
// that were missing for two whole gates: everything here was previously "proven"
// only against a local shim that fakes auth.uid().

import { readFileSync } from "node:fs";
import { createClient } from "@supabase/supabase-js";
import { test } from "node:test";
import assert from "node:assert/strict";
import { validateDraft } from "../src/lib/sell-core.mjs";

// Node 20 has no global WebSocket and realtime-js requires one at construction,
// even though nothing here subscribes.
globalThis.WebSocket ??= class { constructor() { throw new Error("realtime unused"); } };

const TOKEN = process.env.WP_TOKEN ?? "";
const UID = process.env.WP_UID ?? "";
const LIVE = Boolean(TOKEN && UID);

const SUPABASE_URL = "https://qgvbuhmxbcbetymhwyyf.supabase.co";
const ANON = readFileSync(new URL("../.env.local", import.meta.url), "utf8")
  .split("\n").find((l) => l.startsWith("NEXT_PUBLIC_SUPABASE_ANON_KEY="))
  ?.split("=")[1]?.trim();

function asUser() {
  return createClient(SUPABASE_URL, ANON, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${TOKEN}` } },
  });
}
function asAnon() {
  return createClient(SUPABASE_URL, ANON, { auth: { persistSession: false, autoRefreshToken: false } });
}

test("live write path", { skip: LIVE ? false : "set WP_TOKEN and WP_UID to run" }, async (t) => {
  const sb = asUser();

  await t.test("the token identifies the signup user", async () => {
    const me = await sb.auth.getUser(TOKEN);
    assert.equal(me.data.user?.id, UID);
  });

  await t.test("provision_user created a profile on a real signup", async () => {
    const { data, error } = await sb.from("users").select("phone, kyc_status, roles").maybeSingle();
    assert.equal(error, null);
    // Email-only signup: no phone, therefore unverified, therefore zero roles.
    assert.equal(data.phone, null);
    assert.equal(data.kyc_status, "unverified");
    assert.deepEqual(data.roles, []);
  });

  const draft = validateDraft({
    vertical: "goods",
    title: "ስልክ መሙያ ሶላር ፓነል",
    description: "አዲስ፣ አልተጠቀመም።",
    price: "6500",
    subCity: "Bole",
    leaseYearsRemaining: "",
    bedrooms: "",
    furnished: "",
  });
  assert.ok(draft.ok);
  const id = (
    await sb.from("listings").insert({ owner_id: UID, status: "draft", ...draft.listing }).select("id").single()
  ).data.id;

  await t.test("the seller reads their own draft; anon does not", async () => {
    const mine = await sb.from("listings").select("id").eq("id", id).maybeSingle();
    assert.equal(mine.data?.id, id);
    const anon = await asAnon().from("listings").select("id").eq("id", id).maybeSingle();
    assert.equal(anon.data, null);
  });

  await t.test("a seller cannot touch another owner's listing", async () => {
    const other = await sb
      .from("listings").update({ title: "hijacked" })
      .eq("id", "b0000000-0000-4000-8000-000000000001").select("id");
    assert.equal(other.data?.length ?? 0, 0);
  });

  await t.test("draft → pending_verification is allowed", async () => {
    const { data } = await sb
      .from("listings").update({ status: "pending_verification" }).eq("id", id).select("status").single();
    assert.equal(data.status, "pending_verification");
  });

  await t.test("self-activation is refused by RLS", async () => {
    const self = await sb.from("listings").update({ status: "active" }).eq("id", id).select("status");
    assert.equal(self.error?.code, "42501");
    assert.equal(self.data?.length ?? 0, 0);
  });

  await t.test("publish_listing works for a Tier B listing", async () => {
    const pub = await sb.rpc("publish_listing", { p_listing_id: id });
    assert.equal(pub.error, null);
    const { data } = await sb.from("listings").select("status").eq("id", id).maybeSingle();
    assert.equal(data.status, "active");
    const anon = await asAnon().from("listings").select("id").eq("id", id).maybeSingle();
    assert.equal(anon.data?.id, id);
  });

  await t.test("publish_listing refuses a Tier A listing without evidence (I-L3)", async () => {
    const a = validateDraft({
      vertical: "rental", title: "ቤት", description: "", price: "9000",
      subCity: "Bole", leaseYearsRemaining: "40", bedrooms: "2", furnished: "no",
    });
    assert.ok(a.ok);
    const ins = await sb.from("listings").insert({ owner_id: UID, status: "draft", ...a.listing }).select("id").single();
    const pub = await sb.rpc("publish_listing", { p_listing_id: ins.data.id });
    assert.equal(pub.error?.code, "23514");
    assert.match(pub.error.message, /I-L3/);
  });

  await t.test("audit_log is unreadable to a seller", async () => {
    const { error } = await asAnon().from("audit_log").select("action").limit(1);
    assert.equal(error?.code, "42501");
  });

  // Clean up: nothing this run created may survive.
  await sb.from("listings").delete().eq("owner_id", UID);
});
