-- 02 · Verification evidence, issuance, badge write-through, expiry (I-V1…I-V4)
begin;
create extension if not exists pgtap;
set search_path = public, extensions;
create schema if not exists tests;
create function tests.throws_code(p_sql text, p_code char(5)) returns boolean
language plpgsql as $$
declare st text;
begin execute p_sql; return false;
exception when others then
  get stacked diagnostics st = returned_sqlstate; return st = p_code;
end $$;
grant usage on schema tests to public;
grant execute on function tests.throws_code(text, char(5)) to public;
select plan(20);

insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('44444444-4444-4444-8444-444444444444', '+251944444444');
-- profiles come from provision_user(); staff designation is a separate,
-- service-role write (roles are never self-assigned — ADR 0003).
update public.users set name = 'Owner'
 where id = '11111111-1111-4111-8111-111111111111';
update public.users set name = 'Hanna T.', roles = array['verifier']
 where id = '44444444-4444-4444-8444-444444444444';

insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining) values
  ('aaaaaaaa-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111',
   'rental', 'A', 'draft', 'ህንፃ አንድ', 12000, 'Bole', 99),
  ('aaaaaaaa-0000-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111',
   'rental', 'A', 'draft', 'ህንፃ ሁለት', 13000, 'Bole', 99);

-- I-V1: a passed row inserted directly must carry full evidence
select ok(tests.throws_code(
  $$insert into public.verifications (subject_type, subject_id, type, status, reference_no, performed_at, expires_at, sla_due_at)
    values ('listing', 'aaaaaaaa-0000-4000-8000-000000000002', 'title_search', 'passed', 'VRF-2026-800009', now(), now() + interval '30 days', now())$$,
  '23514'),
  'I-V1: a passed verification without a named verifier is rejected');
-- I-V2
select ok(tests.throws_code(
  $$insert into public.verifications (subject_type, subject_id, type, status, sla_due_at)
    values ('listing', 'aaaaaaaa-0000-4000-8000-000000000002', 'title_search', 'failed', now())$$,
  '23514'),
  'I-V2: a failed verification must record findings or a report');
-- I-V4
select ok(tests.throws_code(
  $$insert into public.verifications (subject_type, subject_id, type, status, assigned_to, assigned_to_name_snapshot,
      reference_no, performed_at, expires_at, sla_due_at)
    values ('listing', 'aaaaaaaa-0000-4000-8000-000000000002', 'title_search', 'passed',
            '44444444-4444-4444-8444-444444444444', 'Hanna T.', 'BAD-REF', now(), now() + interval '30 days', now())$$,
  '23514'),
  'I-V4: reference numbers must match VRF-YYYY-NNNNNN');

-- authorization: anon + non-staff cannot issue
select set_config('request.jwt.claim.sub', '', true);
set local role anon;
select ok(tests.throws_code(
  $$select public.issue_verification('listing', 'aaaaaaaa-0000-4000-8000-000000000001',
      'title_search', '44444444-4444-4444-8444-444444444444', '[]'::jsonb, '[]'::jsonb, 30)$$, '42501'),
  'anonymous cannot call issue_verification');
reset role;

select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
set local role authenticated;
select ok(tests.throws_code(
  $$select public.issue_verification('listing', 'aaaaaaaa-0000-4000-8000-000000000001',
      'title_search', '44444444-4444-4444-8444-444444444444', '[]'::jsonb, '[]'::jsonb, 30)$$, '42501'),
  'a non-staff authenticated user cannot issue a verification');
reset role;

-- staff issuance writes verification + badge fields + audit in one transaction
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
set local role authenticated;
select ok(
  (select public.issue_verification('listing', 'aaaaaaaa-0000-4000-8000-000000000001',
      'title_search', '44444444-4444-4444-8444-444444444444',
      '[{"item":"deed_matches_owner","result":"pass"}]'::jsonb,
      '["boundary survey not re-run"]'::jsonb, 30) is not null),
  'staff issuance succeeds and returns the verification id');
reset role;

select ok(
  (select reference_no ~ '^VRF-[0-9]{4}-[0-9]{6}$' from public.verifications
    where subject_id = 'aaaaaaaa-0000-4000-8000-000000000001' and status = 'passed'),
  'the verification carries a well-formed reference number');
select is(
  (select verification_ref from public.listings where id = 'aaaaaaaa-0000-4000-8000-000000000001'),
  (select reference_no from public.verifications where subject_id = 'aaaaaaaa-0000-4000-8000-000000000001' and status = 'passed'),
  'the listing badge fields were written in the same transaction');
select is(
  (select verifier_id from public.listings where id = 'aaaaaaaa-0000-4000-8000-000000000001'),
  '44444444-4444-4444-8444-444444444444'::uuid,
  'the listing names the verifier (attribution on the badge)');
select is(
  (select count(*) from public.audit_log where action = 'issue_verification'),
  1::bigint,
  'issuance wrote exactly one audit row in the same transaction');
select is(
  (select assigned_to_name_snapshot from public.verifications
    where subject_id = 'aaaaaaaa-0000-4000-8000-000000000001' and status = 'passed'),
  'Hanna T.',
  'the verification snapshots the verifier name for the Evidence Sheet');

-- I-V3 via RPC
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
set local role authenticated;
select ok(tests.throws_code(
  $$select public.issue_verification('listing', 'aaaaaaaa-0000-4000-8000-000000000001',
      'title_search', '44444444-4444-4444-8444-444444444444', '[]'::jsonb, '[]'::jsonb, 30)$$, '23505'),
  'I-V3: issuing while a live verification exists is refused');
reset role;

-- publish: owner, Tier A, with live verification → allowed; badge fields intact
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
set local role authenticated;
select lives_ok(
  $$select public.publish_listing('aaaaaaaa-0000-4000-8000-000000000001')$$,
  'a Tier A listing with a live verification publishes');
reset role;

-- expiry suspends the listing and clears badge fields (staff/cron context: no JWT sub)
select set_config('request.jwt.claim.sub', '', true);
update public.verifications
   set performed_at = now() - interval '2 hours', expires_at = now() - interval '1 minute'
 where subject_id = 'aaaaaaaa-0000-4000-8000-000000000001' and status = 'passed';

select is(public.expire_verification(null), 1, 'expire_verification transitions exactly one lapsed verification');
select is(
  (select status::text from public.verifications where subject_id = 'aaaaaaaa-0000-4000-8000-000000000001' order by created_at desc limit 1),
  'expired', 'the lapsed verification is now expired');
select is(
  (select status::text from public.listings where id = 'aaaaaaaa-0000-4000-8000-000000000001'),
  'expired', 'D-003: the affected active listing was moved to expired (doc 04 enum)');
select is(
  (select count(*) from public.listings where id = 'aaaaaaaa-0000-4000-8000-000000000001'
     and verification_ref is null and verified_at is null),
  1::bigint, 'expired listing carries no stale badge fields');
select is(
  (select count(*) from public.audit_log where action = 'expire_verification'),
  1::bigint, 'expiry wrote its audit row');

-- re-issuance after expiry allowed
select set_config('request.jwt.claim.sub', '44444444-4444-4444-8444-444444444444', true);
set local role authenticated;
select ok(
  (select public.issue_verification('listing', 'aaaaaaaa-0000-4000-8000-000000000001',
      'title_search', '44444444-4444-4444-8444-444444444444', '[]'::jsonb, '[]'::jsonb, 30) is not null),
  'a fresh verification can be issued after the previous one expired');
-- bounds
select ok(tests.throws_code(
  $$select public.issue_verification('listing', 'aaaaaaaa-0000-4000-8000-000000000002',
      'title_search', '44444444-4444-4444-8444-444444444444', '[]'::jsonb, '[]'::jsonb, 0)$$, '22023'),
  'validity of 0 days is rejected');
reset role;

select * from finish();
rollback;
