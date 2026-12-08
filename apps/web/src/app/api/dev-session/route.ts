// TEST-ONLY endpoint: sets a Supabase session cookie from a token pair.
//
// This exists so the post-OTP surfaces can be exercised end-to-end before OTP is
// built. It is disabled unless DEV_SESSION_ENABLED=1 is set in the environment, and
// it refuses to run in a Vercel deployment at all — so it cannot be reached on the
// live site even if the flag were set by accident.
//
// When OTP lands this file should be DELETED: the browser client will write the
// cookie itself through signInWithOtp + verifyOtp, and nothing needs this.

import { NextResponse, type NextRequest } from "next/server";
import { createServerClient, type CookieOptions } from "@supabase/ssr";

export async function POST(req: NextRequest) {
  if (process.env.DEV_SESSION_ENABLED !== "1") {
    return NextResponse.json({ error: "disabled" }, { status: 404 });
  }
  if (process.env.VERCEL) {
    return NextResponse.json({ error: "not available on a deployment" }, { status: 404 });
  }

  const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";
  if (!url || !anon) return NextResponse.json({ error: "unconfigured" }, { status: 500 });

  const body = (await req.json().catch(() => null)) as
    | { access_token?: string; refresh_token?: string }
    | null;
  if (!body?.access_token || !body.refresh_token) {
    return NextResponse.json({ error: "access_token and refresh_token required" }, { status: 400 });
  }

  const res = NextResponse.json({ ok: true });
  const sb = createServerClient(url, anon, {
    cookies: {
      getAll: () => [],
      setAll: (list: { name: string; value: string; options: CookieOptions }[]) => {
        for (const { name, value, options } of list) res.cookies.set(name, value, options);
      },
    },
  });

  const { error } = await sb.auth.setSession({
    access_token: body.access_token,
    refresh_token: body.refresh_token,
  });
  if (error) return NextResponse.json({ error: error.message }, { status: 401 });
  return res;
}
