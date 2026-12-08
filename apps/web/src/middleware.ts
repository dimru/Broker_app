// Refreshes the Supabase auth cookie on every navigation.
//
// Why this exists at all: a server component cannot write cookies, so if the access
// token expires mid-session nothing would renew it and the user would silently
// become anonymous on their next page load. Middleware is the one place Next lets us
// write to the response, and `@supabase/ssr` is designed around exactly this shape.
//
// It is a no-op today — with no sign-in surface, no request carries a session cookie
// and the refresh returns immediately. It is here now so that the OTP surface, when
// it lands, does not also have to retrofit session lifetime.

import { NextResponse, type NextRequest } from "next/server";
import { createServerClient, type CookieOptions } from "@supabase/ssr";

export async function middleware(request: NextRequest) {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";

  // Unconfigured build: pass through untouched. Pages already render an honest
  // "not configured" state; failing here would turn that into a 500.
  if (!url || !anon) return NextResponse.next({ request });

  // The response Next will actually send. Rebuilt whenever cookies change, because
  // headers set on a stale response object are lost.
  let response = NextResponse.next({ request });

  const sb = createServerClient(url, anon, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (list: { name: string; value: string; options: CookieOptions }[]) => {
        // Mirror onto the request first, so server components reading cookies in
        // this same pass see the refreshed value rather than the one that arrived.
        for (const { name, value } of list) request.cookies.set(name, value);
        response = NextResponse.next({ request });
        for (const { name, value, options } of list) response.cookies.set(name, value, options);
      },
    },
  });

  // Touching auth is what performs the refresh.
  await sb.auth.getUser();
  return response;
}

export const config = {
  // Skip static assets and Next internals; refreshing a session for a font file is
  // pure overhead on every image request.
  matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)"],
};
