#!/usr/bin/env bash
# Shared helpers: locate Postgres binaries, manage the local test cluster.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PGDATA="${PGDATA:-/tmp/pgdata}"
PGPORT="${PGPORT:-55432}"
PGHOST="${PGHOST:-/tmp}"          # unix socket dir (Supabase local default is host-local too)
export PGDATA PGPORT PGHOST
export PGUSER="${PGUSER:-postgres}"

if [[ -z "${PG_BIN:-}" ]]; then
  # pg_config on Debian/Ubuntu is a *wrapper* in /usr/bin; its dirname holds no
  # server binaries. --bindir is the authoritative answer (e.g.
  # /usr/lib/postgresql/17/bin). dirname-of-command is only a last resort.
  bindir="$(pg_config --bindir 2>/dev/null || true)"
  if [[ -n "$bindir" && -x "$bindir/initdb" ]]; then
    PG_BIN="$bindir"
  elif [[ -n "$(command -v pg_config || true)" ]]; then
    PG_BIN="$(dirname "$(command -v pg_config)")"
  else
    latest="$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)"
    [[ -n "$latest" ]] || { echo "FATAL: no PostgreSQL installation found" >&2; exit 1; }
    PG_BIN="$latest"
  fi
fi
export PG_BIN

psql_admin() { "$PG_BIN/psql" -v ON_ERROR_STOP=1 -X -q "$@"; }

cluster_running() {
  "$PG_BIN/pg_isready" -h "$PGHOST" -p "$PGPORT" -q 2>/dev/null
}

ensure_cluster() {
  if [[ ! -d "$PGDATA/base" ]]; then
    echo "· initdb $PGDATA"
    "$PG_BIN/initdb" -D "$PGDATA" -U postgres --auth=trust -E UTF8 --locale=C.UTF-8 >/dev/null
    {
      echo "unix_socket_directories = '$PGHOST'"
      echo "listen_addresses = '127.0.0.1'"
      echo "shared_preload_libraries = 'pg_cron'"
      echo "cron.database_name = 'postgres'"
    } >> "$PGDATA/postgresql.conf"
  fi
  if ! cluster_running; then
    echo "· starting cluster on $PGHOST:$PGPORT"
    if ! "$PG_BIN/pg_ctl" -D "$PGDATA" -l /tmp/pg.log -o "-p $PGPORT" -w start >/dev/null; then
      # pg_cron must be preloaded to be creatable, but the test suite does not
      # need it: expiry is exercised as a staff-context RPC call and scheduling
      # is deferred to migration 0009 on the Supabase platform (which preloads
      # pg_cron itself). So a host whose package cannot be loaded must degrade,
      # not fail the build. Any OTHER startup error is still fatal.
      if grep -q 'could not access file "pg_cron"' /tmp/pg.log 2>/dev/null; then
        echo "WARN: pg_cron cannot be preloaded on this host; continuing without it" >&2
        echo "      (scheduling stays deferred to migration 0009 — see 0001's NOTICE)" >&2
        sed -i "/^shared_preload_libraries = 'pg_cron'$/d;/^cron\.database_name = 'postgres'$/d" "$PGDATA/postgresql.conf"
        : > /tmp/pg.log
        if ! "$PG_BIN/pg_ctl" -D "$PGDATA" -l /tmp/pg.log -o "-p $PGPORT" -w start >/dev/null; then
          echo "FATAL: cluster failed to start even without pg_cron; log follows" >&2
          sed 's/^/    /' /tmp/pg.log >&2 || true
          exit 1
        fi
      else
        echo "FATAL: cluster failed to start; server log follows" >&2
        sed 's/^/    /' /tmp/pg.log >&2 || true
        exit 1
      fi
    fi
  fi
}

fresh_db() {
  local db="$1"
  psql_admin -d postgres -c "drop database if exists $db" >/dev/null
  psql_admin -d postgres -c "create database $db" >/dev/null
}

apply_sql_file() {
  local db="$1" f="$2"
  psql_admin -d "$db" -f "$f" >/dev/null
}

db_url() { echo "postgresql://${PGUSER}@/${1}?host=${PGHOST}&port=${PGPORT}"; }
