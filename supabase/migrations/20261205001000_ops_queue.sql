-- 0010 · Ops queue read path
--
-- The verifications table grants SELECT to authenticated, but its only policy
-- exposes rows with status = 'passed' (correct for customers: evidence, nothing
-- else). Staff need to see requests that are still in flight — and must not force
-- us to widen the customer-facing policy to get them.
--
-- So: a security-definer view that checks is_staff() itself. Non-staff get zero
-- rows, not an error, because a queue endpoint that 42501s for a customer is a
-- useful probing signal and a bad UX.
--
-- Subject titles are resolved for listings only; other subject types legitimately
-- have no title and render as null (the console shows the id and type).

create or replace view public.ops_verification_queue
with (security_invoker = false)
as
select
  v.id,
  v.subject_type,
  v.subject_id,
  l.title                                        as subject_title,
  v.type,
  v.status,
  v.sla_due_at,
  v.created_at,
  v.assigned_to,
  v.assigned_to_name_snapshot
from public.verifications v
left join public.listings l
  on v.subject_type = 'listing' and l.id = v.subject_id
where v.status in ('requested', 'queued', 'in_progress')
  and public.is_staff();

-- Views need explicit grants in Supabase's setup; anon never gets anything.
revoke all on public.ops_verification_queue from public, anon;
grant select on public.ops_verification_queue to authenticated;

comment on view public.ops_verification_queue is
  'Staff-only queue of in-flight verifications. Returns zero rows to non-staff (is_staff() in the WHERE).';

-- Verification that the guard is load-bearing: a non-staff role must see nothing.
-- (pgTAP coverage lives in the next test file; this comment records the intent.)
