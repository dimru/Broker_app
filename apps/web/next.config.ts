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
};

export default config;
