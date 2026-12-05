-- 01 · D-001 tier constraints and the badgeless-active guarantee (I-L1…I-L5)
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

select plan(10);

-- ── fixtures (superuser) ────────────────────────────────────────────────────
insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222');

insert into public.users (id, phone_e164) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222');

insert into public.sub_cities (name_am, name_en) values ('ቦሌ', 'Bole') on conflict do nothing;

insert into public.ops_verifiers (id, full_name, role) values
  ('33333333-3333-4333-8333-333333333333', 'Test Verifier', 'lawyer');

-- helper: one draft rental owned by user 1
insert into public.listings (id, owner_id, tier, vertical, status, title_am, lease_years_remaining)
values ('aaaaaaaa-0000-4000-8000-000000000001',
        '11111111-1111-4111-8111-111111111111',
        'A', 'rental', 'draft', 'የሙከራ ህንፃ', 99);

-- a live passed verification for that listing (direct insert, superuser — simulates ops output)
insert into public.verifications
  (id, listing_id, state, verifier_id, verifier_name_snapshot, reference_no,
   verified_at, expires_at)
values
  ('bbbbbbbb-0000-4000-8000-000000000001',
   'aaaaaaaa-0000-4000-8000-000000000001', 'passed',
   '33333333-3333-4333-8333-333333333333', 'Test Verifier', 'VRF-2026-900001',
   now() - interval '1 day', now() + interval '30 days');

-- ── I-L1 vertical/tier ──────────────────────────────────────────────────────
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, tier, vertical, title_am, lease_years_remaining)
    values ('11111111-1111-4111-8111-111111111111', 'B', 'rental', 'ሙከራ', 99)$$,
  '23514'
), 'I-L1: a rental cannot be Tier B');

select ok(tests.throws_code(
  $$insert into public.listings (owner_id, tier, vertical, title_am, lease_years_remaining)
    values ('11111111-1111-4111-8111-111111111111', 'A', 'property_sale', 'ሙከራ', 99)$$,
  '23514'
), 'I-L1: a property sale cannot be Tier A');

-- ── I-L2 lease years ────────────────────────────────────────────────────────
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, tier, vertical, title_am)
    values ('11111111-1111-4111-8111-111111111111', 'B', 'property_sale', 'ሙከራ')$$,
  '23514'
), 'I-L2: property sale without lease_years_remaining is rejected');

select lives_ok(
  $$insert into public.listings (owner_id, tier, vertical, status, title_am, lease_years_remaining, published_at)
    values ('11111111-1111-4111-8111-111111111111', 'B', 'property_sale', 'active', 'የሙከራ ቤት', 99, now())$$,
  'I-L2: property sale with lease_years_remaining=99 goes active (Tier B needs no badge)'
);

select lives_ok(
  $$insert into public.listings (owner_id, tier, vertical, status, title_am)
    values ('11111111-1111-4111-8111-111111111111', 'A', 'vehicle', 'draft', 'የሙከራ መኪና')$$,
  'I-L2: vehicles carry no lease years'
);

-- ── I-L4 tier B never verified ─────────────────────────────────────────────
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, tier, vertical, title_am, verification_ref)
    values ('11111111-1111-4111-8111-111111111111', 'B', 'general_goods', 'ሙከራ',
            'bbbbbbbb-0000-4000-8000-000000000001')$$,
  '23514'
), 'I-L4: a Tier B listing can never carry a verification_ref');

-- ── I-L3 no active Tier A without live verification ────────────────────────
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, tier, vertical, status, title_am, lease_years_remaining, published_at)
    values ('11111111-1111-4111-8111-111111111111', 'A', 'rental', 'active', 'ሙከራ', 99, now())$$,
  '23514'
), 'I-L3: an active Tier A row without any verification_ref is rejected by CHECK');

-- expired verification cannot back an active listing (trigger path)
insert into public.listings (id, owner_id, tier, vertical, status, title_am, lease_years_remaining)
values ('aaaaaaaa-0000-4000-8000-000000000002',
        '11111111-1111-4111-8111-111111111111', 'A', 'rental', 'draft', 'ሙከራ 2', 99);

insert into public.verifications
  (id, listing_id, state, verifier_id, verifier_name_snapshot, reference_no, verified_at, expires_at)
values
  ('bbbbbbbb-0000-4000-8000-000000000002',
   'aaaaaaaa-0000-4000-8000-000000000002', 'passed',
   '33333333-3333-4333-8333-333333333333', 'Test Verifier', 'VRF-2026-900002',
   now() - interval '60 days', now() - interval '1 day');  -- lapsed, cron not yet run

select ok(tests.throws_code(
  $$update public.listings
       set status = 'active', published_at = now(),
           verification_ref = 'bbbbbbbb-0000-4000-8000-000000000002'
     where id = 'aaaaaaaa-0000-4000-8000-000000000002'$$,
  '23514'
), 'I-L3: an expired verification cannot back an active listing');

-- live verification succeeds
select lives_ok(
  $$update public.listings
       set status = 'active', published_at = now(),
           verification_ref = 'bbbbbbbb-0000-4000-8000-000000000001'
     where id = 'aaaaaaaa-0000-4000-8000-000000000001'$$,
  'I-L3: an active Tier A row backed by a live verification is accepted'
);

-- I-L5 published_at (tested on a Tier B row so no verification logic is involved)
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, tier, vertical, status, title_am, lease_years_remaining)
    values ('11111111-1111-4111-8111-111111111111', 'B', 'property_sale', 'active', 'ሙከራ 3', 99)$$,
  '23514'
), 'I-L5: active without published_at is rejected');

select * from finish();
rollback;
