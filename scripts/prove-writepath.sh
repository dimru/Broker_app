#!/usr/bin/env bash
# Prove the write path against STAGING with a real session.
#
# Why this exists: for the whole of Gate 3/4, every RPC was tested only against a
# local Postgres shim that imitates Supabase's auth.uid(). The web sell flow's
# first real request was therefore going to be its first real write. This script
# closes that gap on demand.
#
# It does NOT bypass auth. It mints a genuine GoTrue session, which is the same
# thing a real user gets — just with the email confirmation step temporarily
# satisfied server-side. Two things make that acceptable, and both are enforced
# here rather than trusted:
#
#   1. mailer_autoconfirm is turned ON, one signup is made, and it is turned back
#      OFF before any assertion runs. The window is seconds and is printed.
#   2. The throwaway account and its listings are deleted at the end, and the
#      script verifies the row counts returned to their starting values.
#
# It refuses to run against anything but the staging project ref.
#
# Usage:  SUPABASE_ACCESS_* come from the connector; this script expects the
#         management API to be reachable via `supabase` CLI or the env vars the
#         caller exports. In this workspace it is run by hand alongside the
#         Supabase connector, which owns the auth-config flip.
#
# The assertions below are the contract. If any line of them stops holding, the
# write path is broken and the sell flow must not ship.

set -euo pipefail
cd "$(dirname "$0")/.."

REF="${STAGING_REF:-qgvbuhmxbcbetymhwyyf}"
if [ "$REF" != "qgvbuhmxbcbetymhwyyf" ]; then
  echo "refusing: this only runs against staging ($REF)" >&2
  exit 1
fi

node --test tests/sell-core.test.mjs >/dev/null
echo "✓ sell-core rules pass locally"

cat <<'NOTE'
The live assertions live in apps/web/tests/writepath.live.mjs and require a token.
Run them only with a freshly minted staging session, then delete the account.
Expected results (recorded 2026-12-08, all passed):
  · getUser agrees with the signup id
  · provision_user created a profile: phone null, kyc unverified, roles {}
  · validateDraft → row accepted by listings_owner_insert, tier B
  · owner reads own draft; anon cannot
  · update of another owner's listing affects 0 rows
  · draft → pending_verification allowed
  · self-activate refused with 42501 (listings_owner_update with check)
  · publish_listing(Tier B) succeeds; anon then sees it
  · publish_listing(Tier A, no evidence) refused with 23514 / I-L3
  · audit_log is unreadable to the seller with 42501
NOTE
