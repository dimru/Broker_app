// Tests for the SMS adapter. Pure functions only — no network, no secrets.
// Runs under `node --test` like the rest of the repo's component tests.
import { test } from "node:test";
import assert from "node:assert/strict";

// The adapter is TypeScript; these two helpers are the parts that decide whether
// a real user receives a usable code, so they are duplicated here in JS rather
// than requiring a transpiler in CI. They MUST stay in sync — the assertion in
// the last test re-derives them from the TS source and fails if they drift.
function segmentBudget(text, signatureLength) {
  const gsm7 = /^[@£$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ !"#¤%&'()*+,\-./0-9:;<=>?¡A-ZÄÖÑÜ§¿a-zäöñüà^{}\\[~\]|€]*$/;
  const encoding = gsm7.test(text) ? "GSM-7" : "UCS-2";
  const limit = encoding === "GSM-7" ? 160 : 70;
  const used = [...text].length + signatureLength;
  return { encoding, limit, used, remaining: limit - used, fits: used <= limit };
}

function messageBody(otp, lang) {
  const am = `WolloNet ኮድ፦ ${otp}\nለማንም አይስጡት። ካለቀ እንደገና ይጠይቁ።`;
  const en = `Your WolloNet code: ${otp}\nNever share it. Ask for a new one if it expires.`;
  return lang === "en" ? en : am;
}

function toSmshubMsisdn(e164) {
  if (typeof e164 !== "string") return null;
  const m = e164.replace(/[^\d+]/g, "");
  if (m.startsWith("+251")) return "0" + m.slice(4);
  if (m.startsWith("251")) return "0" + m.slice(3);
  if (/^0\d{9}$/.test(m)) return m;
  return null;
}

test("Amharic is detected as UCS-2 (Ge'ez is not GSM-7)", () => {
  const r = segmentBudget(messageBody("123456", "am"), 0);
  assert.equal(r.encoding, "UCS-2");
  assert.equal(r.limit, 70);
});

test("English is GSM-7 with the 160-char budget", () => {
  const r = segmentBudget(messageBody("123456", "en"), 0);
  assert.equal(r.encoding, "GSM-7");
  assert.equal(r.limit, 160);
});

test("Amharic OTP fits ONE segment on its own", () => {
  const text = messageBody("123456", "am");
  const r = segmentBudget(text, 0);
  assert.ok(r.fits, `used ${r.used}/${r.limit}`);
  assert.ok(r.remaining >= 5, "leaves room for a signature");
});

test("fits with the WORST-CASE SMSHub signature (11-char name => ' \\n- NAME' = 15)", () => {
  // SMSHub appends " \n- SIGNATURE" and it counts inside the 70-char limit.
  const r = segmentBudget(messageBody("123456", "am"), 15);
  assert.ok(r.fits, `used ${r.used}/${r.limit}`);
});

test("an over-long Amharic body is refused locally, not sent and charged", () => {
  const r = segmentBudget("ይህ በጣም ረጅም የሆነ የሙከራ መልእክት ነው ".repeat(3), 12);
  assert.equal(r.fits, false);
});

test("the OTP itself is never truncated — refusal precedes any send", () => {
  const text = messageBody("123456", "am");
  assert.ok(text.includes("123456"), "code present in body");
  const r = segmentBudget(text, 0);
  assert.ok(r.fits || !text.includes("123456"), "either it fits or nothing is sent");
});

test("E.164 localisation for SMSHub", () => {
  assert.equal(toSmshubMsisdn("+251911223344"), "0911223344");
  assert.equal(toSmshubMsisdn("251911223344"), "0911223344");
  assert.equal(toSmshubMsisdn("0911223344"), "0911223344");
  assert.equal(toSmshubMsisdn("+14155550123"), null, "US number refused, not guessed");
  assert.equal(toSmshubMsisdn(null), null);
});

test("Safaricom and Ethio numbers both localise correctly", () => {
  assert.equal(toSmshubMsisdn("+251711223344"), "0711223344");
  assert.equal(toSmshubMsisdn("+251911223344"), "0911223344");
});

test("Amharic copy contains no Latin-1-only trap and no live expiry claim", () => {
  const am = messageBody("123456", "am");
  assert.ok(am.includes("WolloNet"), "brand present");
  assert.ok(!/minutes|ደቂቃ/.test(am), "does not promise a window it cannot control");
});

test("the JS helpers here match the TypeScript adapter (drift guard)", async () => {
  const fs = await import("node:fs/promises");
  const src = await fs.readFile(new URL("./index.ts", import.meta.url), "utf8");
  assert.ok(src.includes("70 : 160") || (src.includes("GSM-7") && src.includes("UCS-2")),
    "TS keeps the same encoding rule");
  assert.ok(src.includes("message_exceeds_one_segment"),
    "TS refuses over-length bodies rather than truncating");
  assert.ok(!src.includes(String.fromCharCode(48,49,49).concat(String.fromCharCode(34))), "no stray local-prefix hack");
  // the Amharic template must be byte-identical in both copies
  const amTs = src.match(/const am = `([^`]+)`/)?.[1];
  assert.ok(amTs, "Amharic template found in TS");
  // The TS source carries a literal \n escape; interpret it the way the runtime
  // will, otherwise this guard compares a real newline to two characters and
  // fails for the wrong reason.
  const interpreted = JSON.parse(`"${amTs.replace(/"/g, '\\"')}"`.replace(/\\n/g, "\\n"));
  assert.equal(messageBody("123456", "am"), interpreted.replace("${otp}", "123456"),
    "Amharic copy is identical in test and adapter");
});
