-- 01 · D-001 tier constraints and the badgeless-active guarantee (I-L1…I-L6)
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
select plan(11);

insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222');
-- profiles are created by provision_user() (ADR 0003) — no hand insert, or the
-- unique phone index would collide and the test would be asserting on a
-- fixture that diverges from the real signup path.

insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining)
values ('aaaaaaaa-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111',
        'rental', 'A', 'draft', 'የሙከራ ህንፃ', 12000, 'Bole', 99);

-- I-L1
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, title, price_etb, sub_city, lease_years_remaining)
    values ('11111111-1111-4111-8111-111111111111', 'rental', 'B', 'ሙከራ', 1, 'Bole', 99)$$, '23514'),
  'I-L1: a rental cannot be Tier B');
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, title, price_etb, sub_city, lease_years_remaining)
    values ('11111111-1111-4111-8111-111111111111', 'sale', 'A', 'ሙከራ', 1, 'Bole', 99)$$, '23514'),
  'I-L1: a sale cannot be Tier A');

-- I-L2
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, title, price_etb, sub_city)
    values ('11111111-1111-4111-8111-111111111111', 'sale', 'B', 'ሙከራ', 1, 'Bole')$$, '23514'),
  'I-L2: sale without lease_years_remaining is rejected');
select lives_ok(
  $$insert into public.listings (owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining, published_at)
    values ('11111111-1111-4111-8111-111111111111', 'sale', 'B', 'active', 'የሙከራ ቤት', 1, 'Bole', 99, now())$$,
  'I-L2: sale with lease_years_remaining=99 goes active (Tier B needs no badge)');
select lives_ok(
  $$insert into public.listings (owner_id, vertical, tier, title, price_etb, sub_city)
    values ('11111111-1111-4111-8111-111111111111', 'vehicle', 'A', 'የሙከራ መኪና', 1, 'Bole')$$,
  'I-L2: vehicles carry no lease years');

-- I-L4
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, title, price_etb, sub_city, verified_at, verification_ref)
    values ('11111111-1111-4111-8111-111111111111', 'goods', 'B', 'ሙከራ', 1, 'Bole', now(), 'VRF-2026-000001')$$, '23514'),
  'I-L4: a Tier B listing can never carry badge fields');

-- I-L3 via CHECK
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining, published_at)
    values ('11111111-1111-4111-8111-111111111111', 'rental', 'A', 'active', 'ሙከራ', 1, 'Bole', 99, now())$$, '23514'),
  'I-L3: an active Tier A row without badge fields is rejected by CHECK');

-- I-L3 with expired badge fields present: trigger must reject
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining,
                                 verified_at, verifier_id, verification_ref, verification_expires_at, published_at)
    values ('11111111-1111-4111-8111-111111111111', 'rental', 'A', 'active', 'ሙከራ', 1, 'Bole', 99,
            now() - interval '60 days', '22222222-2222-4222-8222-222222222222', 'VRF-2026-000002',
            now() - interval '1 day', now())$$, '23514'),
  'I-L3: an expired badge cannot back an active listing (trigger)');

-- I-L5
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining)
    values ('11111111-1111-4111-8111-111111111111', 'sale', 'B', 'active', 'ሙከራ', 1, 'Bole', 99)$$, '23514'),
  'I-L5: active without published_at is rejected');

-- I-L6
select ok(tests.throws_code(
  $$update public.listings set verification_expires_at = now() - interval '1 day', verified_at = now()
     where id = 'aaaaaaaa-0000-4000-8000-000000000001'$$, '23514'),
  'I-L6: badge expiry must be after verification date');

-- search vector is generated
select is(
  (select count(*) from public.listings where search_vector is not null),
  (select count(*) from public.listings),
  'search_vector is generated on every row');

select * from finish();
rollback;
