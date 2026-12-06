// ─── providers: SMSHub / Africa's Talking adapters (ADR 0004) ───────────────
//
// Provider-agnostic boundary: `sendHookCall` is the single function the
// send_sms hook calls. Swapping providers means changing SMS_PROVIDER and the
// adapter below — never the hook contract, never GoTrue config.
//
// Two facts from a real production integration (Felege-Yordanos app, Nov 2026)
// that the marketing docs do not state:
//   1. ONE SEGMENT PER REQUEST. A longer message is rejected, not split.
//      Amharic (Ge'ez) is UCS-2: 70 chars/segment. Latin: 160.
//   2. THE ACCOUNT SIGNATURE COUNTS INSIDE THAT LIMIT. It is appended by
//      SMSHub as " \n- SIGNATURE", so our copy must budget for it.
// These are asserted in the tests rather than trusted to comments.

export type SmsProvider = "smshub" | "africastalking" | "console";

export interface SmsResult {
  ok: boolean;
  provider: SmsProvider;
  messageId?: string;
  /** machine-readable failure, safe to log and to show to ops */
  error?: string;
  /** how many characters were left/over the one-segment budget */
  segmentNote?: string;
}

const SMSHUB_ENDPOINT = "https://api.smshub.et/api/sms";
const AT_ENDPOINT = "https://api.africastalking.com/version1/messaging";

/** SMSHub accepts local form for Ethiopian numbers; it detects the network itself. */
export function toSmshubMsisdn(e164: string | null): string | null {
  if (typeof e164 !== "string") return null;
  const m = e164.replace(/[^\d+]/g, "");
  if (m.startsWith("+251")) return "0" + m.slice(4);
  if (m.startsWith("251")) return "0" + m.slice(3);
  if (/^0\d{9}$/.test(m)) return m;
  return null;
}

/**
 * Segment budget. Amharic/Ge'ez is not in the GSM-7 alphabet, so any non-Latin
 * character forces UCS-2 for the WHOLE message (70 chars). Latin messages get 160.
 * The signature is appended by SMSHub and counts inside the limit.
 */
export function segmentBudget(text: string, signatureLength: number): {
  encoding: "GSM-7" | "UCS-2";
  limit: number;
  used: number;
  remaining: number;
  fits: boolean;
} {
  // eslint-disable-next-line no-control-regex
  const gsm7 = /^[@£$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ !"#¤%&'()*+,\-./0-9:;<=>?¡A-ZÄÖÑÜ§¿a-zäöñüà^{}\\[~\]|€]*$/;
  const encoding = gsm7.test(text) ? "GSM-7" : "UCS-2";
  const limit = encoding === "GSM-7" ? 160 : 70;
  const used = [...text].length + signatureLength;
  return { encoding, limit, used, remaining: limit - used, fits: used <= limit };
}

/** Amharic first (launch market), English second. No stated expiry — see ADR 0004. */
export function messageBody(otp: string, lang?: string): string {
  // 47 chars + SMSHub's appended signature (up to ~15) = 62/70 UCS-2. The original
  // copy was 61 chars and would have been REJECTED for every Amharic user once
  // the signature was added — caught by providers.test.mjs, not in production.
  const am = `WolloNet ኮድ፦ ${otp}\nለማንም አይስጡት። ካለቀ እንደገና ይጠይቁ።`;
  const en = `Your WolloNet code: ${otp}\nNever share it. Ask for a new one if it expires.`;
  return lang === "en" ? en : am;
}

async function sendViaSmshub(
  msisdn: string,
  text: string,
  apiKey: string,
  signatureLength: number,
): Promise<SmsResult> {
  const seg = segmentBudget(text, signatureLength);
  if (!seg.fits) {
    // Refuse locally: the provider charges for the request and rejects it, and a
    // truncated verification code is worse than an error the caller can handle.
    return {
      ok: false,
      provider: "smshub",
      error: "message_exceeds_one_segment",
      segmentNote: `${seg.encoding} ${seg.used}/${seg.limit}`,
    };
  }

  try {
    const res = await fetch(SMSHUB_ENDPOINT, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify({ msisdn, text }),
    });

    const raw = await res.text();
    let parsed: any = null;
    try { parsed = JSON.parse(raw); } catch { /* keep raw for the log */ }

    if (!res.ok) {
      console.error("smshub rejected", res.status, raw.slice(0, 200));
      return {
        ok: false,
        provider: "smshub",
        error: parsed?.error_type ?? `http_${res.status}`,
      };
    }

    return {
      ok: true,
      provider: "smshub",
      messageId: parsed?.data?.message_id ?? parsed?.data?.id ?? undefined,
    };
  } catch (err) {
    console.error("smshub network failure", (err as Error)?.message);
    return { ok: false, provider: "smshub", error: "network" };
  }
}

async function sendViaAfricasTalking(
  e164: string,
  text: string,
  apiKey: string,
  username: string,
  senderId?: string,
): Promise<SmsResult> {
  try {
    const res = await fetch(AT_ENDPOINT, {
      method: "POST",
      headers: {
        apiKey,
        Accept: "application/json",
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: new URLSearchParams({
        username,
        to: e164,
        message: text,
        ...(senderId ? { from: senderId } : {}),
      }),
    });

    const raw = await res.text();
    let ok = res.ok;
    try {
      const rec = JSON.parse(raw)?.SMSMessageData?.Recipients?.[0];
      if (rec && rec.status !== "Success") ok = false;
    } catch { /* non-JSON body */ }

    if (!ok) {
      console.error("africastalking rejected", res.status, raw.slice(0, 200));
      return { ok: false, provider: "africastalking", error: `http_${res.status}` };
    }
    return { ok: true, provider: "africastalking" };
  } catch (err) {
    console.error("africastalking network failure", (err as Error)?.message);
    return { ok: false, provider: "africastalking", error: "network" };
  }
}

/**
 * The one entry point the send_sms hook uses. `console` prints and succeeds —
 * development only, and it can never be selected in production (guarded by the
 * caller, which refuses to boot without a real provider there).
 */
export async function sendHookCall(
  e164: string,
  text: string,
  provider: SmsProvider,
  secrets: {
    smshubApiKey?: string;
    atApiKey?: string;
    atUsername?: string;
    atSenderId?: string;
    signatureLength?: number;
  },
): Promise<SmsResult> {
  if (provider === "console") {
    console.log("[console-sms] to=%s text=%s", e164, text);
    return { ok: true, provider: "console" };
  }

  if (provider === "smshub") {
    const msisdn = toSmshubMsisdn(e164);
    if (!msisdn) return { ok: false, provider, error: "unsupported_number" };
    if (!secrets.smshubApiKey) return { ok: false, provider, error: "sms_not_configured" };
    return sendViaSmshub(msisdn, text, secrets.smshubApiKey, secrets.signatureLength ?? 0);
  }

  if (!secrets.atApiKey || !secrets.atUsername) {
    return { ok: false, provider, error: "sms_not_configured" };
  }
  return sendViaAfricasTalking(e164, text, secrets.atApiKey, secrets.atUsername, secrets.atSenderId);
}

// ─── the hook ──────────────────────────────────────────────────────────────

// Supabase Auth `send_sms` hook — provider-agnostic (ADR 0004).
//
// Default provider is SMSHub (smshub.et): an Addis Ababa aggregator that
// onboards individuals with a Fayda National ID, which means OTP can go live
// before the business licence exists. Africa's Talking remains selectable as
// the documented fallback (doc 04 §14) via SMS_PROVIDER.
//
// Deployed with verify_jwt=false because GoTrue calls this server-to-server;
// the shared-secret check below is therefore the only thing standing between a
// stranger and a paid SMS, so it runs first and fails closed.

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return new Response("method not allowed", { status: 405 });

  // ── Caller authentication ───────────────────────────────────────────────────
  // A MISSING secret still 401s every caller rather than returning a
  // configuration error: otherwise the endpoint announces its state to
  // strangers, and the auth path itself cannot be exercised before the secret
  // exists — so an ordering bug here would stay invisible until launch day.
  const hookSecret = Deno.env.get("SMS_HOOK_SECRET");
  const auth = req.headers.get("authorization") ?? "";
  const presented = auth.startsWith("Bearer ") ? auth.slice(7) : "";

  if (!hookSecret) {
    console.error("send-sms: SMS_HOOK_SECRET not configured — rejecting all callers");
    return json({ error: "unauthorized" }, 401);
  }

  let mismatch = presented.length !== hookSecret.length ? 1 : 0;
  for (let i = 0; i < hookSecret.length; i++) {
    mismatch |= (presented.charCodeAt(i) ?? 0) ^ hookSecret.charCodeAt(i);
  }
  if (mismatch !== 0) {
    console.error("send-sms: caller secret mismatch");
    return json({ error: "unauthorized" }, 401);
  }

  let payload: any;
  try {
    payload = await req.json();
  } catch {
    return json({ error: "bad_json" }, 400);
  }

  const e164 = payload?.user?.phone;
  const otp = payload?.sms?.otp;
  if (typeof e164 !== "string" || !otp) {
    // Never log the number or the code (PDP 1321/2024 treats both as personal data).
    console.error("send-sms: unusable payload");
    return json({ error: "unsupported_number" }, 400);
  }

  const provider = (Deno.env.get("SMS_PROVIDER") ?? "smshub") as SmsProvider;

  const result = await sendHookCall(
    e164,
    messageBody(otp, payload?.user?.user_metadata?.lang),
    provider,
    {
      smshubApiKey: Deno.env.get("SMSHUB_API_KEY"),
      atApiKey: Deno.env.get("AT_API_KEY"),
      atUsername: Deno.env.get("AT_USERNAME"),
      atSenderId: Deno.env.get("AT_SENDER_ID"),
      // SMSHub appends " \n- SIGNATURE" inside the 70-char UCS-2 budget.
      // 15 = an 11-character signed name plus separator (worst case).
      signatureLength: Number(Deno.env.get("SMS_SIGNATURE_LENGTH") ?? "15"),
    },
  );

  if (!result.ok) {
    console.error("send-sms failed", result.provider, result.error, result.segmentNote ?? "");
    return json({ error: result.error, segment: result.segmentNote }, 502);
  }

  return json({}, 200);
});
