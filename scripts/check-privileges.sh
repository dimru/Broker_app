#!/usr/bin/env bash
# Privilege gate — the class of bug that 67 green pgTAP assertions could not see.
#
# pgTAP runs as the migration role, where EXECUTE on every function is implicit.
# That hid two real defects found during Gate 2:
#   · is_staff() was executable by postgres ONLY — every staff RPC would have
#     raised "permission denied for function is_staff" in production, because
#     RLS policies and SECURITY DEFINER bodies run as `authenticated`.
#   · helper/trigger functions (set_updated_at, assert_listing_verification_live)
#     were executable by `anon` — needless public API surface.
#
# This gate asserts the privilege contract directly, as the roles themselves.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
cd "$REPO_ROOT"
ensure_cluster

db="brand_priv_gate"
fresh_db "$db"
apply_sql_file "$db" supabase/tests/helpers/local_auth_shim.sql
for f in supabase/migrations/*.sql; do apply_sql_file "$db" "$f"; done

fail=0
expect() {  # expect <sql> <expected t|f|literal> <label>
  local out
  out="$(psql_admin -d "$db" -tA -c "$1" 2>&1)" || { echo "✗ $3 — query failed: $out"; fail=1; return; }
  # psql -tA prints booleans as t/f; accept either spelling at the call site.
  [[ "$2" == "true" ]] && set -- "$1" "t" "$3"
  [[ "$2" == "false" ]] && set -- "$1" "f" "$3"
  if [[ "$out" == "$2" ]]; then echo "✓ $3"; else echo "✗ $3 — got '$out', expected '$2'"; fail=1; fi
}

# ── clients must be able to run what the policies call ──────────────────────
expect "select has_function_privilege('authenticated','public.is_staff()','execute')" true \
  "authenticated can execute is_staff() — RLS and staff RPCs depend on it"
expect "select has_function_privilege('anon','public.is_staff()','execute')" false \
  "anon cannot execute is_staff()"

# ── the RPC surface is authenticated-only ───────────────────────────────────
for fn in "public.issue_verification(text, uuid, public.verification_type, uuid, jsonb, jsonb, integer, text, numeric)" \
          "public.expire_verification(uuid)" \
          "public.publish_listing(uuid)"; do
  short="${fn%(*}"
  expect "select has_function_privilege('anon','$fn','execute')" false \
    "anon cannot execute ${short#public.}"
  expect "select has_function_privilege('authenticated','$fn','execute')" true \
    "authenticated can execute ${short#public.} (RLS decides who may)"
done

# ── internals are nobody's, except the owners that need them ────────────────
for fn in "public.write_audit(text, text, uuid, jsonb)" \
          "public.set_updated_at()" \
          "public.assert_listing_verification_live()" \
          "public.provision_user()" \
          "public.refresh_kyc_phone_verified()" \
          "public.protect_users_privileged_columns()"; do
  short="${fn%(*}"
  expect "select has_function_privilege('anon','$fn','execute')" false \
    "anon cannot execute ${short#public.}"
  expect "select has_function_privilege('authenticated','$fn','execute')" false \
    "authenticated cannot execute ${short#public.}"
done

# ── and the one pure helper clients legitimately need ───────────────────────
expect "select has_function_privilege('anon','public.normalize_et_phone(text)','execute')" true \
  "anon can execute normalize_et_phone() — harmless, useful for input validation"

# ── the security boundary that matters most ─────────────────────────────────
expect "select public.normalize_et_phone('0911223344')" "+251911223344" \
  "normalization is correct on the live cluster"

expect "select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
        where n.nspname='public' and p.prosecdef
          and p.proname in ('issue_verification','expire_verification','publish_listing')" 3 \
  "all three client-callable RPCs are SECURITY DEFINER"

# An RLS-enabled table with no policy is default-deny; an RLS-ENABLED table that
# is *also* still owned by a client-writable role would not be. Assert the latter.
expect "select count(*) from information_schema.table_privileges
        where table_schema='public' and grantee='anon'
          and privilege_type in ('INSERT','UPDATE','DELETE')" 0 \
  "anon holds no write privilege on any public table"

echo
if [[ $fail -ne 0 ]]; then echo "✗ privilege gates FAILED"; exit 1; fi
echo "✓ privilege gates passed"
