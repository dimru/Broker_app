import type { NextConfig } from "next";

// Bundle budget is enforced by the CI grep in .github/workflows/ci.yml, not here;
// this config only needs to keep the runtime honest.
const config: NextConfig = {
  reactStrictMode: true,
  poweredByHeader: false,
  // Staging data lives in a single Supabase project; images will come from
  // Cloudflare R2 (not yet provisioned). Until then there are no remote images,
  // so the allowlist stays empty rather than wildcarded.
  images: { remotePatterns: [] },
  // The preview harness reaches dev over 127.0.0.1 and the sandbox proxy, not
  // "localhost". Next 16 blocks dev-only resources from unknown origins, and
  // that silently kills the client runtime — the page renders but never
  // hydrates. Development only; production is unaffected.
  allowedDevOrigins: ["127.0.0.1", "0.0.0.0", "*.e2b.app"],
};

export default config;
