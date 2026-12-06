-- 06 · Identity / OTP provisioning (ADR 0003)
--
-- These tests insert ONLY into auth.users and let provision_user() do its job.
-- The Phase 0 fixtures inserted both rows by hand, which is precisely why the
-- missing-provisioning hole was invisible to 67 green assertions.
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
select plan(31);

-- ── normalize_et_phone ────────────────────────────────────────────────────────
select is(public.normalize_et_phone('0911223344'),      '+251911223344', 'local 09… normalizes');
select is(public.normalize_et_phone('0711223344'),      '+251711223344', 'local 07… normalizes');
select is(public.normalize_et_phone('+251 91 122 3344'), '+251911223344', 'spaced E.164 normalizes');
select is(public.normalize_et_phone('251911223344'),    '+251911223344', 'bare country code normalizes');
select is(public.normalize_et_phone('+14155550123'),    null,            'US number is not an ET mobile');
select is(public.normalize_et_phone('0911'),            null,            'short garbage is rejected');

-- ── provisioning on signup ───────────────────────────────────────────────────
-- an UNCONFIRMED signup still gets a profile (needed to own drafts) but not kyc
insert into auth.users (id, phone) values
  ('00000000-0000-4000-8000-0000000000a1', '+251911000001');

select is(
  (select count(*) from public.users where id = '00000000-0000-4000-8000-0000000000a1'),
  1::bigint, 'profile row created by the trigger — not by the fixture');
select is(
  (select kyc_status from public.users where id = '00000000-0000-4000-8000-0000000000a1'),
  'unverified', 'unconfirmed phone ⇒ kyc unverified');
select is(
  (select phone from public.users where id = '00000000-0000-4000-8000-0000000000a1'),
  '+251911000001', 'phone mirrored in canonical form');

-- confirmation arrives later by UPDATE (OTP verified)
update auth.users
   set phone_confirmed_at = now()
 where id = '00000000-0000-4000-8000-0000000000a1';
select is(
  (select kyc_status from public.users where id = '00000000-0000-4000-8000-0000000000a1'),
  'phone_verified', 'confirming the OTP lifts kyc to phone_verified');

-- already-confirmed signup (returning user re-signing in via a fresh row path)
insert into auth.users (id, phone, phone_confirmed_at) values
  ('00000000-0000-4000-8000-0000000000a2', '+251911000002', now());
select is(
  (select kyc_status from public.users where id = '00000000-0000-4000-8000-0000000000a2'),
  'phone_verified', 'signup with confirmed phone is verified immediately');

-- ── diaspora / reviewer: no +251 number ──────────────────────────────────────
insert into auth.users (id, phone, phone_confirmed_at) values
  ('00000000-0000-4000-8000-0000000000a3', '+14155550123', now());
select is(
  (select count(*) from public.users where id = '00000000-0000-4000-8000-0000000000a3'),
  1::bigint, 'non-Ethiopian number still gets a profile (diaspora / reviewer)');
select is(
  (select phone from public.users where id = '00000000-0000-4000-8000-0000000000a3'),
  null, 'foreign number is stored as NULL, not as a fake +251');
select is(
  (select kyc_status from public.users where id = '00000000-0000-4000-8000-0000000000a3'),
  'unverified', 'foreign number does not grant phone_verified');

-- ── properties of the trigger ────────────────────────────────────────────────
select is(
  (select count(*) from pg_trigger
    where tgname = 'on_auth_user_created' and not tgisinternal),
  1::bigint, 'provisioning trigger exists on auth.users');
select is(
  (select count(*) from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'provision_user'
      and p.prosecdef),
  1::bigint, 'provision_user is SECURITY DEFINER (runs without client privileges)');

-- nothing attacker-controlled is copied: name stays null, roles stay empty
select is(
  (select name from public.users where id = '00000000-0000-4000-8000-0000000000a1'),
  null, 'name is never taken from signup metadata');
select is(
  (select roles from public.users where id = '00000000-0000-4000-8000-0000000000a1'),
  '{}'::text[], 'roles are empty at provisioning — staff promotion is separate');

-- can the trigger be called directly by a client? no. (psql here is superuser,
-- so an EXECUTE attempt would succeed regardless — assert on the ACL instead.)
select ok(
  not has_function_privilege('authenticated', 'public.provision_user()', 'execute'),
  'provision_user() is not executable by authenticated');
select ok(
  not has_function_privilege('anon', 'public.provision_user()', 'execute'),
  'provision_user() is not executable by anon');

-- the permission bug this migration fixed: RLS policies and staff RPCs call
-- is_staff() while running as `authenticated`, so it MUST be executable there.
select ok(
  has_function_privilege('authenticated', 'public.is_staff()', 'execute'),
  'authenticated can execute is_staff() — policies depend on it');
select ok(
  not has_function_privilege('anon', 'public.is_staff()', 'execute'),
  'anon cannot execute is_staff()');
select ok(
  not has_function_privilege('anon', 'public.write_audit(text, text, uuid, jsonb)', 'execute'),
  'write_audit is not touchable by anon');
select ok(
  not has_function_privilege('authenticated', 'public.set_updated_at()', 'execute'),
  'trigger helpers are not client-executable');

-- ── privilege guards: a customer cannot promote themselves ───────────────────
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-0000000000a1', true);

set local role authenticated;
select ok(
  tests.throws_code(
    $$ update public.users set roles = array['admin']
        where id = '00000000-0000-4000-8000-0000000000a1' $$,
    '42501'),
  'customer cannot assign themselves admin (42501)');
select ok(
  tests.throws_code(
    $$ update public.users set kyc_status = 'verified'
        where id = '00000000-0000-4000-8000-0000000000a1' $$,
    '42501'),
  'customer cannot lift their own kyc_status (42501)');
select ok(
  tests.throws_code(
    $$ update public.users set trust_score = 99
        where id = '00000000-0000-4000-8000-0000000000a1' $$,
    '42501'),
  'customer cannot write trust_score (42501)');
select ok(
  tests.throws_code(
    $$ update public.users set phone = '+251911999999'
        where id = '00000000-0000-4000-8000-0000000000a1' $$,
    '42501'),
  'customer cannot swap their phone without re-verification (42501)');

-- but the permitted columns still work
select lives_ok(
  $$ update public.users set name = 'Selam', lang = 'am'
      where id = '00000000-0000-4000-8000-0000000000a1' $$,
  'customer can still edit name and lang');
reset role;

-- ── system and staff may promote (the one audited write path) ────────────────
-- internal work carries no JWT claim
select set_config('request.jwt.claim.sub', '', true);
update public.users set roles = array['verifier']
 where id = '00000000-0000-4000-8000-0000000000a1';
select is(
  (select roles from public.users where id = '00000000-0000-4000-8000-0000000000a1'),
  array['verifier'], 'system promotion is not blocked by the guard');

-- a staff session may also write privileged columns (ops tooling, Gate 11)
update public.users set roles = array['ops']
 where id = '00000000-0000-4000-8000-0000000000a2';
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-0000000000a2', true);
select lives_ok(
  $$ update public.users set kyc_status = 'id_submitted'
      where id = '00000000-0000-4000-8000-0000000000a2' $$,
  'staff session may advance kyc_status');
select set_config('request.jwt.claim.sub', '', true);

select * from finish();
rollback;
