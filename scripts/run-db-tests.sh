#!/usr/bin/env bash
# Run the full migration set + pgTAP suite against real Postgres, then an
# out-of-band RLS check over a real network connection as the anon role.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
cd "$REPO_ROOT"

ensure_cluster

TEST_DB="brand_test"
RUN_DB="brand_rls_check"

echo "── fresh databases ──────────────────────────────────────────────"
fresh_db "$TEST_DB"
fresh_db "$RUN_DB"

echo "── local auth shim (mirrors Supabase auth schema/roles) ─────────"
apply_sql_file "$TEST_DB" supabase/tests/helpers/local_auth_shim.sql
apply_sql_file "$RUN_DB"  supabase/tests/helpers/local_auth_shim.sql

echo "── applying migrations ──────────────────────────────────────────"
for f in supabase/migrations/*.sql; do
  printf '   %s\n' "$(basename "$f")"
  apply_sql_file "$TEST_DB" "$f"
  apply_sql_file "$RUN_DB" "$f"
done

echo "── reference seed ────────────────────────────────────────────────"
apply_sql_file "$TEST_DB" supabase/seed.sql

echo
echo "── pgTAP suite ───────────────────────────────────────────────────"
"$PG_BIN/psql" -X -d "$TEST_DB" -tA -c "create extension if not exists pgtap" >/dev/null
status=0
for f in supabase/tests/[0-9]*_test.sql; do
  name="$(basename "$f" .sql)"
  echo "▶ $name"
  out="$("$PG_BIN/psql" -X -d "$TEST_DB" -tA -f "$f" 2>&1)" || {
    echo "$out"; echo "✗ $name failed to run"; status=1; continue; }
  not_ok="$(grep -c '^not ok' <<<"$out" || true)"
  echoed="$(grep -c '^ok ' <<<"$out" || true)"
  echo "$out" | grep -E '^(ok|not ok)' | sed 's/^/    /' || true
  # read the plan the file declared and compare to assertions actually executed
  expected_plan="$(sed -n 's/.*select plan(\([0-9]*\)).*/\1/p' "$f" | head -1)"
  if [[ "$not_ok" == "0" && "$echoed" == "$expected_plan" ]]; then
    echo "  ── PASS: $echoed/$expected_plan assertions"
  else
    echo "  ── FAIL: $echoed ok / $not_ok not-ok / plan $expected_plan"
    status=1
  fi
  echo
done

echo "── out-of-band RLS check (real connection, role=anon) ───────────"
apply_sql_file "$RUN_DB" supabase/tests/rls_readonly_fixture.sql
u="$(db_url "$RUN_DB")"
# make the anon role assumable on the scratch connection (idempotent)
psql_admin -d "$RUN_DB" -c "grant anon to postgres" >/dev/null 2>&1 || true
psql_admin -d "$RUN_DB" -c "grant anon to authenticated" >/dev/null 2>&1 || true

visible="$("$PG_BIN/psql" -X -tA "$u" -c "set role anon; select count(*) from public.listings;" | tail -1)"
visible_id="$("$PG_BIN/psql" -X -tA "$u" -c "set role anon; select id from public.listings;" | tail -1)"
# a refusal makes psql exit 1; that is the expected outcome, so swallow the status
denied="$("$PG_BIN/psql" -X -tA "$u" -c "set role anon; select count(*) from public.audit_log;" 2>&1 | tail -1 || true)"

check() { # label expected actual
  if [[ "$2" == "$3" ]]; then echo "  ✓ $1"; else echo "  ✗ $1 — expected [$2] got [$3]"; status=1; fi
}
check "anon sees exactly 1 active listing (2 rows exist: draft + active)" "1" "$visible"
check "the row visible to anon is the active one" "aaaaaaaa-0000-4000-8000-000000000002" "$visible_id"
case "$denied" in
  *"permission denied"*) echo "  ✓ anon is denied SELECT on audit_log" ;;
  *) echo "  ✗ anon was NOT denied audit_log — got [$denied]"; status=1 ;;
esac

echo
if [[ "$status" == "0" ]]; then
  echo "════════ ALL DATABASE GATES PASSED ════════"
else
  echo "════════ DATABASE GATES FAILED ════════"
fi
exit "$status"
