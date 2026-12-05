-- 03 · RLS deny-cases against real Postgres. No mocks: role switching + jwt claims.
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

select plan(13);

-- ── fixtures ────────────────────────────────────────────────────────────────
insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),   -- user A
  ('22222222-2222-4222-8222-222222222222', '+251922222222');   -- user B

insert into public.users (id, phone_e164) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222');

insert into public.sub_cities (name_am, name_en) values ('ቦሌ', 'Bole') on conflict do nothing;

insert into public.ops_verifiers (id, full_name, role) values
  ('33333333-3333-4333-8333-333333333333', 'Test Verifier', 'lawyer');

-- A's draft (Tier A rental), A's active Tier B listing, B's draft
insert into public.listings (id, owner_id, tier, vertical, status, title_am, lease_years_remaining)
values
  ('aaaaaaaa-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111',
   'A', 'rental', 'draft', 'የ A ረቂቅ', 99),
  ('aaaaaaaa-0000-4000-8000-00000000000a', '22222222-2222-4222-8222-222222222222',
   'B', 'general_goods', 'draft', 'የ B ረቂቅ', NULL);

insert into public.listings (id, owner_id, tier, vertical, status, title_am, published_at)
values
  ('aaaaaaaa-0000-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111',
   'B', 'general_goods', 'active', 'የ A ገበያ', now());

-- a pending verification (staff-internal) that anon must not see
insert into public.verifications (listing_id, state) values
  ('aaaaaaaa-0000-4000-8000-000000000001', 'pending');

-- ── anonymous ──────────────────────────────────────────────────────────────
select set_config('request.jwt.claim.sub', '', true);
set local role anon;

select results_eq(
  $$select id from public.listings order by id$$,
  $$values ('aaaaaaaa-0000-4000-8000-000000000002'::uuid)$$,
  'anon sees exactly the active listing — no drafts from anyone'
);

select is(
  (select count(*) from public.verifications),
  0::bigint,
  'anon sees no pending verifications (evidence surface only shows passed rows)'
);

select ok(tests.throws_code(
  $$select public.publish_listing('aaaaaaaa-0000-4000-8000-000000000001')$$,
  '42501'
), 'anon holds no EXECUTE grant on publish_listing');
reset role;

-- ── authenticated as user A ────────────────────────────────────────────────
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
set local role authenticated;

select results_eq(
  $$select id from public.listings order by id$$,
  $$values ('aaaaaaaa-0000-4000-8000-000000000001'::uuid),
           ('aaaaaaaa-0000-4000-8000-000000000002'::uuid)$$,
  'user A sees own draft + own active listing, and never B''s draft'
);

select is(
  (select count(*) from public.users where id = '22222222-2222-4222-8222-222222222222'),
  0::bigint,
  'user A cannot read user B''s profile'
);

update public.listings set title_am = 'ተጠልፏል'
 where id = 'aaaaaaaa-0000-4000-8000-00000000000a';
reset role;
select is(
  (select title_am from public.listings where id = 'aaaaaaaa-0000-4000-8000-00000000000a'),
  'የ B ረቂቅ',
  'user A cannot update B''s draft (RLS USING filters the row: 0 rows changed)'
);
set local role authenticated;

select ok(tests.throws_code(
  $$insert into public.listings (owner_id, tier, vertical, title_am, lease_years_remaining)
    values ('22222222-2222-4222-8222-222222222222', 'A', 'rental', 'ሙከራ', 99)$$,
  '42501'
), 'user A cannot create a listing owned by B');

-- give A's draft a live verification so the trigger passes and the RLS WITH CHECK is the thing that objects
reset role;
insert into public.verifications
  (id, listing_id, state, verifier_id, verifier_name_snapshot, reference_no, verified_at, expires_at)
values
  ('bbbbbbbb-0000-4000-8000-000000000001',
   'aaaaaaaa-0000-4000-8000-000000000001', 'passed',
   '33333333-3333-4333-8333-333333333333', 'Test Verifier', 'VRF-2026-700001',
   now() - interval '1 hour', now() + interval '30 days');

set local role authenticated;
select ok(tests.throws_code(
  $$update public.listings
       set status = 'active', published_at = now(),
           verification_ref = 'bbbbbbbb-0000-4000-8000-000000000001'
     where id = 'aaaaaaaa-0000-4000-8000-000000000001'$$,
  '42501'
), 'an owner cannot self-activate a listing by direct UPDATE, even with a live verification — publish_listing is the only route');

select ok(tests.throws_code(
  $$insert into public.verifications (listing_id, state) values
      ('aaaaaaaa-0000-4000-8000-000000000001', 'pending')$$,
  '42501'
), 'no INSERT grant on verifications: clients structurally cannot mint evidence');

select ok(tests.throws_code(
  $$select * from public.audit_log$$,
  '42501'
), 'audit_log is invisible to authenticated clients');

select ok(tests.throws_code(
  $$select * from public.staff_members$$,
  '42501'
), 'staff_members is invisible to authenticated clients');

select ok(tests.throws_code(
  $$select public.publish_listing('aaaaaaaa-0000-4000-8000-00000000000b')$$,
  'P0002'
), 'publishing an unknown listing fails cleanly');
reset role;

-- ── publish path: owner, tier A, no verification → refused ─────────────────
select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
set local role authenticated;

insert into public.listings (id, owner_id, tier, vertical, status, title_am, lease_years_remaining)
values ('aaaaaaaa-0000-4000-8000-00000000000c', '22222222-2222-4222-8222-222222222222',
        'A', 'rental', 'draft', 'የ B ኪራይ', 99);

select ok(tests.throws_code(
  $$select public.publish_listing('aaaaaaaa-0000-4000-8000-00000000000c')$$,
  '23514'
), 'D-001: a Tier A listing cannot be published without a live verification — the RPC refuses');
reset role;

select * from finish();
rollback;
