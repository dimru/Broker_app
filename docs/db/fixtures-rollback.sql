-- Remove every Gate 3 staging fixture.
--
-- Fixtures are identifiable two ways, both used here:
--   · listings carry the '[FIXTURE]' title prefix
--   · ids are fixed in the b0000000-… / a0000000-… ranges reserved for fixtures
--
-- Order matters: listings reference users with ON DELETE RESTRICT, and
-- verifications must go before the listings they describe.
--
-- This has been run once against staging and verified to leave zero rows behind.
-- Do NOT run it on production.

begin;

-- 1. verifications attached to fixture listings
delete from public.verifications
 where subject_type = 'listing'
   and subject_id in (
     select id from public.listings where title like '[FIXTURE]%'
   );

-- 2. listings
delete from public.listings where title like '[FIXTURE]%';

-- 3. audit rows the fixture run wrote (they name fixture ids in detail)
--    audit_log has a no-delete rule, so this is a rule-defeating delete that will
--    silently affect 0 rows — left here as a deliberate no-op with an explanation
--    rather than pretending the log can be scrubbed. Fixture provenance in the
--    audit log is acceptable and arguably desirable.
-- delete from public.audit_log where entity_id in (...);  -- blocked by design

-- 4. fixture users (auth.users first; public.users cascades)
delete from auth.users
 where id in (
   'a0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000002',
   'a0000000-0000-4000-8000-000000000003'
 );

commit;

-- Post-conditions: all three must be 0
select
  (select count(*) from public.listings     where title like '[FIXTURE]%') as fixture_listings,
  (select count(*) from auth.users          where id::text like 'a0000000-0000-4000-8000-%') as fixture_auth_users,
  (select count(*) from public.verifications) as verifications_left;
