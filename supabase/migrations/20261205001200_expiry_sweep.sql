-- 0011 · Expiry, enforced three ways (doc 04 §5.2's own mandate)
--
-- Doc 04 says: "Expiry enforced three ways, deliberately redundant: write-time
-- constraint · nightly pg_cron flips + re-tiers listings · read-time UI render rule
-- so stale badge never shows even if cron lags."
--
-- Audited 2026-12-08 against staging: only one of the three existed.
--
--   write-time   PRESENT. trg_live_verification rejects an expired badge on write,
--                and badge_fields_verify_first bounds it structurally.
--   scheduled    ABSENT. cron.job was empty; pg_cron was installed on the project
--                but nothing was ever scheduled. Migration 0001's NOTICE said
--                "scheduling deferred to 0009" — 0009 turned out to be identity,
--                and nothing ever picked the task up.
--   read-time    PRESENT, but bounded. attachBadges() calls reconcileBadge() with
--                no explicit `now`, so it reconciles against the render clock and
--                an expired badge does not render. The exposure is the ISR window:
--                browse and home carry `revalidate = 60`, so a lapsed seal can be
--                served for up to a minute. That is acceptable; what is not is the
--                listing's STATE, which this migration fixes.
--
-- So the real gap is narrower than "the seal lies", and stating it precisely
-- matters. What was reproduced on staging: a Tier A listing stayed `status =
-- 'active'` with a full green seal one minute after its evidence expired, with
-- nothing due to ever correct it. The next request would have rendered it grey,
-- but the row never left the active set — D-003 says a lapsed Tier A listing
-- "moves to 'expired' … never left live behind a stale badge". It sat in browse
-- forever, ranked alongside verified listings, and the ops queue had no signal.
-- The seal would have stopped being green; the listing would not have stopped
-- being sold as one.
--
-- This migration adds the two missing defences. Neither is decorative: each is
-- tested to fail independently (09_expiry_sweep_test.sql).

-- ── (1) the sweep, callable by a scheduler with no JWT ────────────────────────
-- expire_verification() already does the correct state transition: passed→expired,
-- active listing→expired, badge fields cleared, audit written. What it lacked was
-- a way to be called *without a user*: it raises 42501 when auth.uid() is present
-- and the caller is not staff, but a pg_cron invocation has auth.uid() = null and
-- runs as the database owner, so it passes. That is intentional and is why this
-- wrapper is narrow rather than a policy change.
--
-- security definer so the schedule can run as postgres without granting the
-- scheduler any table rights at all.
create or replace function public.sweep_expired_verifications()
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  -- No caller is trusted here beyond "is this the owner". A signed-in non-staff
  -- user must not be able to trigger a marketplace-wide sweep as a side effect.
  if auth.uid() is not null and not public.is_staff() then
    raise exception 'not authorized: the expiry sweep is a system job' using errcode = '42501';
  end if;

  n := public.expire_verification(null);

  -- Report, do not raise: a sweep that throws leaves the scheduler's job history
  -- unhelpful and, on Supabase, silently retries. Zero lapsed rows is the normal
  -- case and must be visible as "0" in cron.job_run_details.
  raise notice 'sweep_expired_verifications: % verification(s) expired', n;
  return n;
end $$;

revoke all on function public.sweep_expired_verifications() from public, anon, authenticated;
-- Deliberately NOT granted to authenticated: staff use expire_verification(uuid)
-- for a single row, and the console should never be able to sweep the table.

-- ── (2) the schedule ─────────────────────────────────────────────────────────
-- pg_cron is only creatable where the host allows it (see 0001). Locally it is
-- usually absent, and the migration set must still apply verbatim — so this
-- section NOTICES and continues, exactly as 0001 established.
--
-- 15 minutes, not nightly. Doc 04 says nightly; that was written before read-time
-- enforcement existed. With a nightly job a badge could outlive its evidence by up
-- to 24 hours, which fails the product promise even though it satisfies the doc.
-- The sweep is one indexed UPDATE over a partial index (verifications_expiry_idx)
-- and returns 0 almost every run, so 15 minutes costs nothing and closes the gap
-- to at most a quarter of an hour. Recorded as a deviation from doc 04 §5.2.
do $$
declare
  cron_db text := coalesce(current_setting('cron.database_name', true), '');
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    raise notice 'pg_cron not installed on this host — sweep not scheduled (the function exists and is tested)';
    return;
  end if;

  if cron_db <> '' and current_database() <> cron_db then
    raise notice 'pg_cron lives in database % — schedule not created here', cron_db;
    return;
  end if;

  -- Re-running the migration set must be idempotent: unschedule by name first.
  perform cron.unschedule(jobid) from cron.job where jobname = 'wollonet-expire-verifications';

  perform cron.schedule(
    'wollonet-expire-verifications',
    '*/15 * * * *',
    'select public.sweep_expired_verifications()'
  );
  raise notice 'scheduled wollonet-expire-verifications every 15 minutes';
end $$;
