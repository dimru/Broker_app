-- 09 · the expiry sweep (migration 0011)
--
-- Doc 04 §5.2 says expiry is enforced three ways, "deliberately redundant". One of
-- them was missing on staging and would have stayed missing: pg_cron was installed
-- but cron.job was empty, and migration 0001's NOTICE pointed at a migration that
-- turned out to be identity.
--
-- These tests are written so that each defence fails on its own. A test that only
-- proves "the function exists" is what let this ship in the first place.
begin;
create extension if not exists pgtap;
set search_path = public, extensions;
select plan(11);

-- ── fixtures ────────────────────────────────────────────────────────────────
-- pgTAP files each own their data; ids are prefixed 09 to stay unique.
select set_config('request.jwt.claim.sub', '', true);
reset role;

insert into auth.users (id, phone) values
  ('00000009-0000-4000-8000-0000000000aa', '+251911090001'),
  ('00000009-0000-4000-8000-0000000000bb', '+251911090002')
on conflict do nothing;

insert into public.users (id, name, phone, kyc_status) values
  ('00000009-0000-4000-8000-0000000000aa', 'Owner Nine', '+251911090001', 'phone_verified'),
  ('00000009-0000-4000-8000-0000000000bb', 'Verifier Nine', '+251911090002', 'phone_verified')
on conflict do nothing;

-- A lapsed verification, written the only way the constraint allows (a passed row
-- that was live when written, then time moved past it).
insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb,
  sub_city, lease_years_remaining, verification_ref, verified_at, verifier_id, verification_expires_at)
values ('00000009-0000-4000-8000-000000000001', '00000009-0000-4000-8000-0000000000aa',
  'rental', 'A', 'draft', 'ስድስት ሺ', 9000, 'Bole', 99,
  'VRF-2026-090001', now() - interval '10 days', '00000009-0000-4000-8000-0000000000bb', now() + interval '10 days');

-- ── the function exists and is not client-callable ──────────────────────────
select is(
  (select count(*) from pg_proc
    where proname = 'sweep_expired_verifications' and prosecdef),
  1::bigint,
  'sweep_expired_verifications exists and is SECURITY DEFINER');

select ok(
  not has_function_privilege('authenticated', 'public.sweep_expired_verifications()', 'execute'),
  'authenticated cannot call the system sweep — staff expire one row, not the table');

select ok(
  not has_function_privilege('anon', 'public.sweep_expired_verifications()', 'execute'),
  'anon cannot call the system sweep');

-- ── it actually expires a lapsed badge ──────────────────────────────────────
-- Insert the verification with a live window so the write-time constraint accepts
-- it, then move the clock back past the expiry, which is what a real lapse is.
insert into public.verifications (subject_type, subject_id, type, status, assigned_to,
  assigned_to_name_snapshot, reference_no, performed_at, expires_at, sla_due_at)
values ('listing', '00000009-0000-4000-8000-000000000001', 'title_search', 'passed',
  '00000009-0000-4000-8000-0000000000bb', 'Verifier Nine', 'VRF-2026-090001',
  now() - interval '10 days', now() + interval '10 days', now());

-- Publish while it is live, as the product does.
select set_config('request.jwt.claim.sub', '00000009-0000-4000-8000-0000000000aa', true);
set local role authenticated;
select public.publish_listing('00000009-0000-4000-8000-000000000001');
reset role;
select set_config('request.jwt.claim.sub', '', true);

select is(
  (select status::text from public.listings where id = '00000009-0000-4000-8000-000000000001'),
  'active',
  'the listing is live while the evidence is live');

-- Now the evidence lapses. Note carefully which row we move: the VERIFICATION.
-- The listing's own denormalised badge fields still say the seal is live, because
-- nothing has corrected them — that is exactly the inconsistency the sweep exists
-- to resolve, and it cannot be reached by writing an expired badge on the listing
-- (the trigger refuses), which is why nothing would ever have fixed it either.
update public.verifications set expires_at = now() - interval '1 minute'
  where reference_no = 'VRF-2026-090001';

-- Measure the sweep against what is actually lapsed rather than a hard-coded 1:
-- a previous test file (or a developer's psql session) may legitimately have left
-- another lapsed row behind, and a test that breaks on that is testing the fixture
-- directory, not the sweep.
create temporary table before_sweep on commit drop as
select
  (select count(*) from public.verifications
     where status = 'passed' and expires_at <= now())            as lapsed,
  (select count(*) from public.verifications
     where status = 'passed' and expires_at > now())             as live;

select is(
  public.sweep_expired_verifications(),
  (select lapsed::int from before_sweep),
  'the sweep expires every lapsed verification and no more');

select is(
  (select status::text from public.verifications where reference_no = 'VRF-2026-090001'),
  'expired',
  'the evidence row moves passed → expired');

select is(
  (select count(*) from public.verifications
     where status = 'passed' and expires_at > now()),
  (select live from before_sweep),
  'live verification rows are untouched — the sweep is not a blunt update');

-- This is the assertion the bug would have failed. D-003: a lapsed Tier A listing
-- "moves to 'expired' … never left live behind a stale badge".
select is(
  (select status::text from public.listings where id = '00000009-0000-4000-8000-000000000001'),
  'expired',
  'D-003: the active listing moves to expired, it is not left live');

select ok(
  (select verification_ref is null and verified_at is null
          and verifier_id is null and verification_expires_at is null
     from public.listings where id = '00000009-0000-4000-8000-000000000001'),
  'the badge fields are cleared — no half-lit seal can survive the sweep');

-- ── it is idempotent and cheap to run often ─────────────────────────────────
select is(
  public.sweep_expired_verifications(),
  0,
  'a second sweep finds nothing — running it every 15 minutes is free');

select is(
  (select count(*) from public.audit_log
    where action = 'expire_verification' and entity_id =
      (select id from public.verifications where reference_no = 'VRF-2026-090001')),
  1::bigint,
  'the expiry is audited exactly once, not once per sweep');

select * from finish();
rollback;
