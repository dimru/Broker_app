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
# 'permission denied' IS the expected answer, and it makes psql exit 1. Under
# set -e + pipefail that killed the script exactly when the gate was working.
# Swallow the status; the assertion below inspects the text, not the exit code.
run_anon() { "$PG_BIN/psql" -X -tA "$u" -c "set role anon; $1" 2>&1 | tail -1 || true; }

[[ "$(run_anon 'select count(*) from public.listings')" == "1" ]] \
  && echo "✓ anon sees only the active listing" || { echo "✗ anon listing visibility wrong"; fail=1; }

# audit_log and ledger_entries are staff-only: no grant at all, so the answer
# must be a hard denial, not an empty set.
for t in audit_log ledger_entries; do
  out="$(run_anon "select count(*) from public.$t")"
  [[ "$out" == *"permission denied"* ]] \
    && echo "✓ anon denied on $t" || { echo "✗ anon unexpectedly reached $t: $out"; fail=1; }
done

# verifications is intentionally different: RLS policy verifications_public_evidence
# grants anon SELECT on PASSED evidence only — that is how the public badge shows its
# proof. The gate therefore asserts BEHAVIOUR, not denial: anon may read passed rows
# (0 here; fixture has none) but can never write, and can never see non-passed rows.
out="$(run_anon "select count(*) from public.verifications where status <> 'passed'")"
[[ "$out" == "0" ]] \
  && echo "✓ anon sees no non-passed verification rows" || { echo "✗ anon read non-passed evidence: $out"; fail=1; }

# verifications has no INSERT/DELETE grant (§ RLS migration line 42) → hard denial
for stmt in "insert into public.verifications (id) values (gen_random_uuid())" \
            "delete from public.verifications"; do
  out="$(run_anon "$stmt")"
  [[ "$out" == *"permission denied"* ]] \
    && echo "✓ anon denied: ${stmt%% *} on verifications" || { echo "✗ anon allowed '${stmt}': $out"; fail=1; }
done

# UPDATE semantics differ: anon holds no column grant for a bare update, so we
# require either a denial OR zero affected rows. What must never happen is an
# actual row changing.
out="$(run_anon "update public.verifications set status = 'passed' returning 1")"
if [[ "$out" == *"permission denied"* || "$out" == "UPDATE 0" || -z "$out" ]]; then
  echo "✓ anon cannot update verifications ($( [[ "$out" == *denied* ]] && echo denied || echo "0 rows"))"
else
  echo "✗ anon update reached rows: $out"; fail=1
fi

# no staff_members table exists (staff role lives on public.users.role); assert the
# users read path is closed to anon instead of poking a table that was never built.
out="$("$PG_BIN/psql" -X -tA "$u" -c "set role anon; select count(*) from public.users" 2>&1 || true)"
[[ "$out" == *"permission denied"* ]] \
  && echo "✓ anon denied on users" || { echo "✗ anon unexpectedly reached users: $out"; fail=1; }

exit "$fail"
