-- 07 · ops queue view — the staff-only read path.
--
-- Named invariant:
--   I-O1 queue_is_staff_only   a non-staff token sees zero rows from
--                              ops_verification_queue, even when rows exist.

begin;
select plan(4);

-- fixtures: a staff user, a customer, and one in-flight verification each.
select set_config('request.jwt.claim.sub', '', true);

insert into auth.users (id, phone, phone_confirmed_at)
values
  ('c0000000-0000-4000-8000-0000000000a1', '+2519110000a1', now()),
  ('c0000000-0000-4000-8000-0000000000b2', '+2519110000b2', now())
on conflict (id) do nothing;

reset role;
update public.users set roles = array['ops','verifier']
 where id = 'c0000000-0000-4000-8000-0000000000a1';

insert into public.verifications (subject_type, subject_id, type, status, sla_due_at, created_at)
values
  ('listing', 'cccccccc-0000-4000-8000-000000000001', 'condition_report', 'requested', now() - interval '1 hour', now() - interval '5 hours')
on conflict do nothing;

-- The row exists in the table regardless of who asks.
select ok(
  (select count(*) from public.verifications where status = 'requested') >= 1,
  'the in-flight verification exists in the table'
);

-- Note: a bare postgres session has no auth.uid(), so is_staff() is false and the
-- view returns zero rows even for the owner. That is the intended behaviour, and
-- it is why the assertions below switch identity rather than assuming the session.

-- customer token: zero rows, and no error
select set_config('request.jwt.claim.sub', 'c0000000-0000-4000-8000-0000000000b2', true);
set local role authenticated;
select is(
  (select count(*)::int from public.ops_verification_queue),
  0,
  'I-O1: a signed-in customer sees zero rows from the ops queue'
);
reset role;

-- staff token: the row is visible
select set_config('request.jwt.claim.sub', 'c0000000-0000-4000-8000-0000000000a1', true);
set local role authenticated;
select cmp_ok(
  (select count(*)::int from public.ops_verification_queue
    where subject_id = 'cccccccc-0000-4000-8000-000000000001'),
  '>=', 1,
  'I-O1: staff see the in-flight verification'
);
reset role;

-- anon cannot even reach the relation
select set_config('request.jwt.claim.sub', '', true);
set local role anon;
select throws_ok(
  'select count(*) from public.ops_verification_queue',
  '42501',
  null,
  'anon has no grant on the ops queue view'
);
reset role;

select * from finish();
rollback;
