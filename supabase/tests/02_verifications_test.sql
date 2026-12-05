-- 02 · Verification evidence invariants and the issue/expire lifecycle (I-V1…I-V4)
begin;
create extension if not exists pgtap;
set search_path = public, extensions;
-- Local helper: assert that a statement raises a given SQLSTATE.
-- We match on code only, never on message text — trigger messages embed UUIDs
-- and timestamps, and pgTAP versions disagree on message matching semantics.
-- Lives in schema `tests` (not pg_temp) so role-switched deny-cases can call it;
-- it is INVOKER, so EXECUTE inside it runs with the caller's rights and RLS applies.
create schema if not exists tests;
create function tests.throws_code(p_sql text, p_code char(5))
returns boolean
language plpgsql
as $$
declare st text;
begin
  execute p_sql;
  return false;
exception when others then
  get stacked diagnostics st = returned_sqlstate;
  return st = p_code;
end;
$$;
grant usage on schema tests to public;
grant execute on function tests.throws_code(text, char(5)) to public;

select plan(19);

-- ── fixtures ────────────────────────────────────────────────────────────────
insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222'),
  ('44444444-4444-4444-8444-444444444444', '+251944444444');

insert into public.users (id, phone_e164) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222'),
  ('44444444-4444-4444-8444-444444444444', '+251944444444');

insert into public.staff_members (user_id, role)
values ('44444444-4444-4444-8444-444444444444', 'verifier_admin');

insert into public.ops_verifiers (id, full_name, role) values
  ('33333333-3333-4333-8333-333333333333', 'Test Verifier', 'lawyer');

insert into public.listings (id, owner_id, tier, vertical, status, title_am, lease_years_remaining)
values
  ('aaaaaaaa-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111',
   'A', 'rental', 'draft', 'ህንፃ አንድ', 99),
  ('aaaaaaaa-0000-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111',
   'A', 'rental', 'draft', 'ህንፃ ሁለት', 99);

-- ── I-V1 / I-V2 evidence constraints ───────────────────────────────────────
select lives_ok(
  $$insert into public.verifications
      (listing_id, state, verifier_id, verifier_name_snapshot, reference_no, verified_at, expires_at)
    values ('aaaaaaaa-0000-4000-8000-000000000002', 'passed',
            '33333333-3333-4333-8333-333333333333', 'Test Verifier', 'VRF-2026-800001',
            now(), now() + interval '30 days')$$,
  'I-V1: passed verification with full evidence is accepted'
);

select ok(tests.throws_code(
  $$insert into public.verifications (listing_id, state, reference_no, verified_at, expires_at)
    values ('aaaaaaaa-0000-4000-8000-000000000002', 'passed', 'VRF-2026-800009',
            now(), now() + interval '30 days')$$,
  '23514'
), 'I-V1: a passed verification without a named verifier is rejected');

select ok(tests.throws_code(
  $$insert into public.verifications (listing_id, state) values
      ('aaaaaaaa-0000-4000-8000-000000000002', 'failed')$$,
  '23514'
), 'I-V2: a failed verification must record why');

select ok(tests.throws_code(
  $$insert into public.verifications
      (listing_id, state, verifier_id, verifier_name_snapshot, reference_no, verified_at, expires_at)
    values ('aaaaaaaa-0000-4000-8000-000000000002', 'passed',
            '33333333-3333-4333-8333-333333333333', 'Test Verifier', 'BAD-REF',
            now(), now() + interval '30 days')$$,
  '23514'
), 'I-V4: reference numbers must match VRF-YYYY-NNNNNN');

select ok(tests.throws_code(
  $$insert into public.verifications
      (listing_id, state, verifier_id, verifier_name_snapshot, reference_no, verified_at, expires_at)
    values ('aaaaaaaa-0000-4000-8000-000000000002', 'passed',
            '33333333-3333-4333-8333-333333333333', 'Test Verifier', 'VRF-2026-800002',
            now(), now() + interval '30 days')$$,
  '23505'
), 'I-V3: a second passed verification for the same listing is impossible at the index level');

-- ── issue_verification authorization ───────────────────────────────────────
select set_config('request.jwt.claim.sub', '', true);
set local role anon;
select ok(tests.throws_code(
  $$select public.issue_verification('aaaaaaaa-0000-4000-8000-000000000001',
      '33333333-3333-4333-8333-333333333333', '[]'::jsonb, '[]'::jsonb, 30)$$,
  '42501'
), 'anonymous cannot call issue_verification');
reset role;

select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
set local role authenticated;
select ok(tests.throws_code(
  $$select public.issue_verification('aaaaaaaa-0000-4000-8000-000000000001',
      '33333333-3333-4333-8333-333333333333', '[]'::jsonb, '[]'::jsonb, 30)$$,
  '42501'
), 'a non-staff authenticated user cannot issue a verification');
reset role;

-- ── staff issuance ─────────────────────────────────────────────────────────
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
set local role authenticated;
select ok(
  (select public.issue_verification('aaaaaaaa-0000-4000-8000-000000000001',
      '33333333-3333-4333-8333-333333333333',
      '[{"item":"deed_matches_owner","result":"pass"}]'::jsonb,
      '["boundary survey not re-run"]'::jsonb,
      30) is not null),
  'staff issuance succeeds and returns the verification id'
);
reset role;

select ok(
  (select reference_no ~ '^VRF-[0-9]{4}-[0-9]{6}$'
     from public.verifications
    where listing_id = 'aaaaaaaa-0000-4000-8000-000000000001' and state = 'passed'),
  'the issued verification carries a well-formed reference number'
);

select is(
  (select count(*) from public.audit_log
    where action = 'issue_verification'
      and entity_type = 'verifications'),
  1::bigint,
  'issuance wrote exactly one audit row in the same transaction'
);

select is(
  (select verifier_name_snapshot from public.verifications
    where listing_id = 'aaaaaaaa-0000-4000-8000-000000000001' and state = 'passed'),
  'Test Verifier',
  'the verification snapshots the verifier name for the Evidence Sheet'
);

-- ── I-V3 via RPC: no second live issuance ──────────────────────────────────
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
set local role authenticated;
select ok(tests.throws_code(
  $$select public.issue_verification('aaaaaaaa-0000-4000-8000-000000000001',
      '33333333-3333-4333-8333-333333333333', '[]'::jsonb, '[]'::jsonb, 30)$$,
  '23505'
), 'I-V3: issuing while a live verification exists is refused');
reset role;

-- ── expiry: state transition + suspension of the active listing ────────────
select set_config('request.jwt.claim.sub', '', true);

update public.listings
   set status = 'active', published_at = now(),
       verification_ref = (select id from public.verifications
                            where listing_id = 'aaaaaaaa-0000-4000-8000-000000000001'
                              and state = 'passed')
 where id = 'aaaaaaaa-0000-4000-8000-000000000001';

-- simulate the clock passing: both timestamps move into the past (the row's own
-- CHECK requires expires_at > verified_at), so the verification has lapsed before cron ran
update public.verifications
   set verified_at = now() - interval '2 hours',
       expires_at  = now() - interval '1 minute'
 where listing_id = 'aaaaaaaa-0000-4000-8000-000000000001' and state = 'passed';

select is(
  public.expire_verification(null),
  1,
  'expire_verification transitions exactly one lapsed verification'
);

select is(
  (select state::text from public.verifications
    where listing_id = 'aaaaaaaa-0000-4000-8000-000000000001'
    order by created_at desc limit 1),
  'expired',
  'the lapsed verification is now expired'
);

select is(
  (select status::text from public.listings where id = 'aaaaaaaa-0000-4000-8000-000000000001'),
  'suspended',
  'D-003: the affected active listing was suspended, not left live behind a stale badge'
);

select is(
  (select count(*) from public.audit_log where action = 'expire_verification'),
  1::bigint,
  'expiry wrote its audit row'
);

-- re-issuance after expiry is allowed
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
set local role authenticated;
select ok(
  (select public.issue_verification('aaaaaaaa-0000-4000-8000-000000000001',
      '33333333-3333-4333-8333-333333333333', '[]'::jsonb, '[]'::jsonb, 30) is not null),
  'a fresh verification can be issued after the previous one expired'
);
reset role;

-- ── parameter bounds ───────────────────────────────────────────────────────
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
set local role authenticated;
select ok(tests.throws_code(
  $$select public.issue_verification('aaaaaaaa-0000-4000-8000-000000000002',
      '33333333-3333-4333-8333-333333333333', '[]'::jsonb, '[]'::jsonb, 0)$$,
  '22023'
), 'validity of 0 days is rejected');
select ok(tests.throws_code(
  $$select public.issue_verification('aaaaaaaa-0000-4000-8000-000000000002',
      '33333333-3333-4333-8333-333333333333', '[]'::jsonb, '[]'::jsonb, 400)$$,
  '22023'
), 'validity beyond 365 days is rejected');
reset role;

select * from finish();
rollback;
