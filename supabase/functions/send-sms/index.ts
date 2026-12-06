// Supabase Auth `send_sms` hook → Africa's Talking (doc 04 §14).
//
// Why a hook at all: Supabase's built-in SMS providers are Twilio, MessageBird,
// Vonage and Textlocal. None of them is an Ethiopian aggregator, and OTP
// deliverability on Ethio Telecom is the one thing this product cannot get
// wrong — a signup that never receives a code is a lost user, silently.
//
// Contract: Supabase posts { user: { phone }, sms: { otp } }. We must return
// 200 with an empty JSON body to accept. Any non-2xx makes GoTrue report the
// OTP request as failed, which is what we want when SMS cannot be sent: a
// "check your phone" screen for a message that never left is worse than an error.
//
// Secrets (never committed): AT_API_KEY, AT_USERNAME, AT_SENDER_ID.
// AT_SENDER_ID must be an alphanumeric sender approved for Ethiopia; Africa's
// Talking provisions it against the business licence (lead time, doc 05 §1).

const AT_ENDPOINT = "https://api.africastalking.com/version1/messaging";

/** +251911223344 → 0911223344 — AT expects the local form for Kenya/Ethiopia. */
function toAtMsisdn(e164) {
  if (typeof e164 !== "string") return null;
  const m = e164.replace(/[^\d+]/g, "");
  if (m.startsWith("+251")) return "0" + m.slice(4);
  if (m.startsWith("251")) return "0" + m.slice(3);
  if (/^0\d{9}$/.test(m)) return m;
  return null; // unknown country: refuse rather than guess a prefix
}

// ADR 0001 fixed the brand as WolloNet; DOMAIN is still [TBD], so the SMS names
// the product and never a URL. Copy is source-first Amharic pending the native
// speaker review flagged for Gate 8 (same review as the badge strings).
const BRAND = "WolloNet";

/** Amharic first (the launch market), English fallback — same copy as the app. */
function messageBody(otp, lang) {
  // Deliberately no stated expiry: the live project's sms_otp_exp is 60 s (set
  // in the Supabase dashboard, not settable via the management API), and copy
  // that lies about the window is worse than copy that omits it.
  const am = `${BRAND} የማረጋገጫ ኮድዎ፦ ${otp}\nይህን ኮድ ለማንም አይስጡ። ካለቀ እንደገና ይጠይቁ።`;
  const en = `Your ${BRAND} verification code: ${otp}\nNever share this code. Request a new one if it expires.`;
  return lang === "en" ? en : am;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("method not allowed", { status: 405 });
  }

  // ── Caller authentication, before anything else ────────────────────────────
  // Deployed with verify_jwt=false because GoTrue calls this server-to-server;
  // without a shared secret it would be a public "send an SMS to any number"
  // endpoint — SMS pumping fraud paid for by us.
  //
  // Order matters: a MISSING secret must still 401 every caller rather than
  // short-circuit with a configuration error. Otherwise the endpoint announces
  // its state to strangers and — as I found the hard way — the auth path cannot
  // be exercised before the secret exists, so an ordering bug here would stay
  // invisible until the day the keys were installed.
  const hookSecret = Deno.env.get("SMS_HOOK_SECRET");
  const auth = req.headers.get("authorization") ?? "";
  const presented = auth.startsWith("Bearer ") ? auth.slice(7) : "";

  if (!hookSecret) {
    console.error("send-sms: SMS_HOOK_SECRET not configured — rejecting all callers");
    return new Response(JSON.stringify({ error: "unauthorized" }), {
      status: 401, headers: { "content-type": "application/json" },
    });
  }

  let mismatch = presented.length !== hookSecret.length ? 1 : 0;
  for (let i = 0; i < hookSecret.length; i++) {
    mismatch |= (presented.charCodeAt(i) ?? 0) ^ hookSecret.charCodeAt(i);
  }
  if (mismatch !== 0) {
    console.error("send-sms: caller secret mismatch");
    return new Response(JSON.stringify({ error: "unauthorized" }), {
      status: 401, headers: { "content-type": "application/json" },
    });
  }

  const apiKey = Deno.env.get("AT_API_KEY");
  const username = Deno.env.get("AT_USERNAME");
  const senderId = Deno.env.get("AT_SENDER_ID");

  // Fail closed and loud. A silently dropped OTP is an invisible outage.
  if (!apiKey || !username) {
    console.error("send-sms: AT_API_KEY/AT_USERNAME not configured");
    return new Response(
      JSON.stringify({ error: "sms_not_configured" }),
      { status: 500, headers: { "content-type": "application/json" } },
    );
  }

  let payload;
  try {
    payload = await req.json();
  } catch {
    return new Response(JSON.stringify({ error: "bad_json" }), { status: 400 });
  }

  const phone = payload?.user?.phone;
  const otp = payload?.sms?.otp;
  const msisdn = toAtMsisdn(phone);

  if (!msisdn || !otp) {
    console.error("send-sms: unusable payload", { phone });
    return new Response(
      JSON.stringify({ error: "unsupported_number" }),
      { status: 400 },
    );
  }

  const body = new URLSearchParams({
    username,
    to: `+251${msisdn.slice(1)}`,
    message: messageBody(otp, payload?.user?.user_metadata?.lang),
    ...(senderId ? { from: senderId } : {}),
  });

  let res;
  try {
    res = await fetch(AT_ENDPOINT, {
      method: "POST",
      headers: {
        apiKey,
        Accept: "application/json",
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body,
    });
  } catch (err) {
    console.error("send-sms: network failure", err?.message);
    return new Response(JSON.stringify({ error: "sms_network" }), { status: 502 });
  }

  const text = await res.text();
  // AT returns per-recipient status in the body even on HTTP 200, so inspect it.
  let ok = res.ok;
  try {
    const parsed = JSON.parse(text);
    const rec = parsed?.SMSMessageData?.Recipients?.[0];
    if (rec && rec.status !== "Success") ok = false;
  } catch {
    // non-JSON body: fall back to the HTTP status
  }

  if (!ok) {
    console.error("send-sms: AT rejected", res.status, text.slice(0, 300));
    return new Response(JSON.stringify({ error: "sms_rejected" }), { status: 502 });
  }

  // Accepted. Deliberately no PII and no OTP in logs.
  return new Response(JSON.stringify({}), {
    status: 200,
    headers: { "content-type": "application/json" },
  });
});
