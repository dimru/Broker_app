-- 03 · RLS deny-cases against real Postgres. Role switching + jwt claims, no mocks.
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
select plan(15);

insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222'),
  ('44444444-4444-4444-8444-444444444444', '+251944444444');
-- provision_user() creates the profiles; names/roles are follow-up writes.
update public.users set name = 'User A'
 where id = '11111111-1111-4111-8111-111111111111';
update public.users set name = 'User B'
 where id = '22222222-2222-4222-8222-222222222222';
update public.users set name = 'Hanna T.', roles = array['verifier']
 where id = '44444444-4444-4444-8444-444444444444';

insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb, sub_city, published_at) values
  ('aaaaaaaa-0000-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111',
   'goods', 'B', 'active', 'የ A ገበያ', 18000, 'Bole', now());
insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining) values
  ('aaaaaaaa-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111',
   'rental', 'A', 'draft', 'የ A ረቂቅ', 12000, 'Bole', 99),
  ('aaaaaaaa-0000-4000-8000-00000000000a', '22222222-2222-4222-8222-222222222222',
   'rental', 'A', 'draft', 'የ B ረቂቅ', 9000, 'Bole', 99);

insert into public.verifications (subject_type, subject_id, type, status, sla_due_at)
values ('listing', 'aaaaaaaa-0000-4000-8000-000000000001', 'title_search', 'queued', now());

-- anonymous
select set_config('request.jwt.claim.sub', '', true);
set local role anon;
select results_eq(
  $$select id from public.listings order by id$$,
  $$values ('aaaaaaaa-0000-4000-8000-000000000002'::uuid)$$,
  'anon sees exactly the active listing — no drafts from anyone');
select is(
  (select count(*) from public.verifications), 0::bigint,
  'anon sees no non-passed verifications');
select ok(tests.throws_code(
  $$select public.publish_listing('aaaaaaaa-0000-4000-8000-000000000001')$$, '42501'),
  'anon holds no EXECUTE grant on publish_listing');
reset role;

-- user A
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
set local role authenticated;
select results_eq(
  $$select id from public.listings order by id$$,
  $$values ('aaaaaaaa-0000-4000-8000-000000000001'::uuid),
           ('aaaaaaaa-0000-4000-8000-000000000002'::uuid)$$,
  'user A sees own rows, never B''s draft');
select is(
  (select count(*) from public.users where id = '22222222-2222-4222-8222-222222222222'), 0::bigint,
  'user A cannot read user B''s profile');
update public.listings set title = 'ተጠልፏል' where id = 'aaaaaaaa-0000-4000-8000-00000000000a';
reset role;
select is(
  (select title from public.listings where id = 'aaaaaaaa-0000-4000-8000-00000000000a'),
  'የ B ረቂቅ',
  'user A cannot update B''s draft (RLS USING filters the row)');
set local role authenticated;
select ok(tests.throws_code(
  $$insert into public.listings (owner_id, vertical, tier, title, price_etb, sub_city, lease_years_remaining)
    values ('22222222-2222-4222-8222-222222222222', 'rental', 'A', 'ሙከራ', 1, 'Bole', 99)$$, '42501'),
  'user A cannot create a listing owned by B');
-- Tier B draft owned by A: no I-L3 trigger involvement, so RLS WITH CHECK is what must object
insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb, sub_city)
values ('aaaaaaaa-0000-4000-8000-00000000000d', '11111111-1111-4111-8111-111111111111',
        'goods', 'B', 'draft', 'የ A ረቂቅ 2', 500, 'Bole');
select ok(tests.throws_code(
  $$update public.listings set status = 'active', published_at = now()
     where id = 'aaaaaaaa-0000-4000-8000-00000000000d'$$, '42501'),
  'an owner cannot self-activate by direct UPDATE — publish_listing is the only route');
-- and a Tier A draft is denied even earlier, by I-L3 (trigger before RLS check)
select ok(tests.throws_code(
  $$update public.listings set status = 'active', published_at = now()
     where id = 'aaaaaaaa-0000-4000-8000-000000000001'$$, '23514'),
  'a Tier A owner cannot self-activate: I-L3 rejects it before RLS even sees the row');
-- badge field protection: A owns the row but cannot forge a badge
select ok(tests.throws_code(
  $$update public.listings set verified_at = now(), verification_ref = 'VRF-2099-999999',
      verifier_id = '44444444-4444-4444-8444-444444444444',
      verification_expires_at = now() + interval '30 days'
     where id = 'aaaaaaaa-0000-4000-8000-000000000001'$$, '42501'),
  'an owner cannot forge badge fields by direct UPDATE (trg_protect_badge_fields)');
select ok(tests.throws_code(
  $$insert into public.verifications (subject_type, subject_id, type, status, sla_due_at)
    values ('listing', 'aaaaaaaa-0000-4000-8000-000000000001', 'title_search', 'queued', now())$$, '42501'),
  'no INSERT grant on verifications: clients structurally cannot mint evidence');
select ok(tests.throws_code($$select * from public.audit_log$$, '42501'),
  'audit_log is invisible to authenticated clients');
select ok(tests.throws_code($$select public.publish_listing('aaaaaaaa-0000-4000-8000-00000000000b')$$, 'P0002'),
  'publishing an unknown listing fails cleanly');
reset role;

-- user B publishing their own Tier A draft without verification
select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
set local role authenticated;
select ok(tests.throws_code(
  $$select public.publish_listing('aaaaaaaa-0000-4000-8000-00000000000a')$$, '23514'),
  'D-001: a Tier A listing cannot be published without a live verification');
reset role;

-- A cannot publish B's draft
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
set local role authenticated;
select ok(tests.throws_code(
  $$select public.publish_listing('aaaaaaaa-0000-4000-8000-00000000000a')$$, '42501'),
  'only the owner may publish');
reset role;

select * from finish();
rollback;
