// The session, as it will exist AFTER OTP lands.
//
// There is no sign-in surface yet — phone OTP is blocked on the SMS provider key.
// But everything downstream of sign-in can be built now, and should be, because
// the session is not the OTP: it is a cookie pair that GoTrue writes once a code
// is verified. `@supabase/ssr` is the supported way to read that cookie on the
// server, so when OTP lands it becomes one `signInWithOtp` call in the client and
// nothing else here changes.
//
// Two readers, deliberately separate:
//   sessionClient()   read-only, for server components. It cannot write cookies,
//                     which is a property of Next's request lifecycle, not a choice.
//   actionClient()    for server actions / route handlers, where writing the
//                     refreshed cookie is allowed.
// Middleware (src/middleware.ts) does the refresh so a read-only component never
// has to.

import { cookies } from "next/headers";
import { createServerClient, type CookieOptions } from "@supabase/ssr";
import type { SupabaseClient } from "@supabase/supabase-js";

function config(): { url: string; anon: string } | null {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";
  return url && anon ? { url, anon } : null;
}

/**
 * A client bound to the caller's session cookies, or null when the environment has
 * no Supabase config at all (the honest-empty-state path the read side already uses).
 *
 * Callers must treat a null return and a null user differently: null means "this
 * build cannot reach a database", while a client whose `getUser()` returns nobody
 * means "signed out" — which, today, is every visitor until OTP ships.
 */
export async function sessionClient(): Promise<SupabaseClient | null> {
  const cfg = config();
  if (!cfg) return null;
  const jar = await cookies();

  return createServerClient(cfg.url, cfg.anon, {
    cookies: {
      getAll: () => jar.getAll(),
      setAll: (list: { name: string; value: string; options: CookieOptions }[]) => {
        try {
          for (const { name, value, options } of list) jar.set(name, value, options);
        } catch {
          // Server components may not set cookies. The middleware refreshes the
          // session on every navigation, so this is a no-op rather than a bug —
          // the same arrangement @supabase/ssr documents for the App Router.
        }
      },
    },
  });
}

/** The signed-in user, or null. Never throws for "no session". */
export async function currentUser(): Promise<{ id: string; email: string | null } | null> {
  const sb = await sessionClient();
  if (!sb) return null;
  const { data } = await sb.auth.getUser();
  if (!data.user) return null;
  return { id: data.user.id, email: data.user.email ?? null };
}
