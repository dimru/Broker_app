#!/usr/bin/env bash
# Standalone RLS gate: proves default-deny over a live connection, independent of pgTAP.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
cd "$REPO_ROOT"
ensure_cluster

db="brand_rls_gate"
fresh_db "$db"
apply_sql_file "$db" supabase/tests/helpers/local_auth_shim.sql
for f in supabase/migrations/*.sql; do apply_sql_file "$db" "$f"; done
apply_sql_file "$db" supabase/tests/rls_readonly_fixture.sql
psql_admin -d "$db" -c "grant anon to postgres" >/dev/null 2>&1 || true

u="$(db_url "$db")"
fail=0
run_anon() { "$PG_BIN/psql" -X -tA "$u" -c "set role anon; $1" 2>&1 | tail -1; }

[[ "$(run_anon 'select count(*) from public.listings')" == "1" ]] \
  && echo "✓ anon sees only the active listing" || { echo "✗ anon listing visibility wrong"; fail=1; }

for t in audit_log ledger_entries verifications staff_members; do
  out="$(run_anon "select count(*) from public.$t")"
  [[ "$out" == *"permission denied"* ]] \
    && echo "✓ anon denied on $t" || { echo "✗ anon unexpectedly reached $t: $out"; fail=1; }
done

exit "$fail"
