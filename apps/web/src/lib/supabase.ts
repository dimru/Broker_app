// Supabase client for server components / server actions.
//
// Uses the anon key ONLY. Every query in this app therefore runs under RLS as
// `anon`, which is exactly the policy set a logged-out visitor gets. If a query
// here can see a row the public shouldn't, that is an RLS bug and the database
// tests should already be red — this file just refuses to paper over it with a
// service key.

import { createClient, type SupabaseClient } from "@supabase/supabase-js";

const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";

/** True when the environment has enough config to query at all. */
export function isConfigured(): boolean {
  return Boolean(url && anonKey);
}

let _client: SupabaseClient | null = null;

/**
 * Server-side anon client. Returns null when unconfigured so pages can render an
 * honest "not configured" state instead of crashing or faking data.
 */
export function serverClient(): SupabaseClient | null {
  if (!isConfigured()) return null;
  if (!_client) {
    _client = createClient(url, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { "x-application-name": "wollonet-web" } },
    });
  }
  return _client;
}
