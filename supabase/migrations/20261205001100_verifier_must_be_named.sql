-- A verification badge names the human who did the work. If that human has no name
-- on file, the badge cannot be issued — and today it fails late, inside the insert,
-- as `passed_requires_evidence`: a message about evidence when the actual problem is
-- a missing name. An ops user reads that and goes looking for the wrong thing.

-- NOTE on the signature: p_type is the enum `verification_type`, not text.
-- Writing `text` here does NOT replace the function — CREATE OR REPLACE keys on the
-- argument types, so it silently creates a SECOND overload. That happened on the
-- first attempt and was caught by 05_schema_sanity (5 definer functions, not 4).
-- The retype was also why the documented happy path started failing: the surviving
-- old signature rejected the call.

-- Fail early, and say the true reason.
create or replace function public.issue_verification(
  p_subject_type    text,
  p_subject_id      uuid,
  p_type            verification_type,
  p_assigned_to     uuid,
  p_checklist       jsonb,
  p_limitations     jsonb,
  p_valid_for_days  integer,
  p_report_url      text default null,
  p_cost_etb        numeric default null
)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_listing record;
  v_name text;
  v_id uuid := gen_random_uuid();
  v_ref text;
begin
  if not public.is_staff() then
    raise exception 'not authorized: verifications are issued by ops staff only' using errcode = '42501';
  end if;
  if p_valid_for_days is null or p_valid_for_days < 1 or p_valid_for_days > 365 then
    raise exception 'p_valid_for_days must be between 1 and 365 (got %)', p_valid_for_days using errcode = '22023';
  end if;
  if p_subject_type not in ('listing', 'property', 'vehicle', 'agent', 'org', 'user') then
    raise exception 'invalid subject_type %', p_subject_type using errcode = '22023';
  end if;

  select name into v_name from public.users where id = p_assigned_to;
  if not found then
    raise exception 'verifier % not found', p_assigned_to using errcode = 'P0002';
  end if;

  -- I-V1 is only satisfiable if the verifier is named. Checking here turns a late
  -- constraint violation into a clear, actionable refusal — and stops a badge being
  -- attributed to "no name" in the first place.
  if v_name is null or btrim(v_name) = '' then
    raise exception 'verifier % has no name on file; a badge must name a person', p_assigned_to
      using errcode = '22023';
  end if;

  if exists (select 1 from public.verifications
             where subject_type = p_subject_type and subject_id = p_subject_id
               and status = 'passed' and expires_at > now()) then
    raise exception 'I-V3: subject already has a live verification; expire it before re-issuing'
      using errcode = '23505';
  end if;

  update public.verifications set status = 'expired'
   where subject_type = p_subject_type and subject_id = p_subject_id
     and status = 'passed' and expires_at <= now();

  v_ref := 'VRF-' || to_char(now(), 'YYYY') || '-' ||
           lpad(nextval('public.verification_ref_seq')::text, 6, '0');

  insert into public.verifications (
    id, subject_type, subject_id, type, status, assigned_to, assigned_to_name_snapshot,
    report_url, reference_no, checklist, limitations, cost_etb,
    sla_due_at, performed_at, expires_at
  ) values (
    v_id, p_subject_type, p_subject_id, p_type, 'passed', p_assigned_to, v_name,
    p_report_url, v_ref, coalesce(p_checklist, '[]'::jsonb), coalesce(p_limitations, '[]'::jsonb),
    p_cost_etb, now(), now(), now() + make_interval(days => p_valid_for_days)
  );

  if p_subject_type = 'listing' then
    select * into v_listing from public.listings where id = p_subject_id;
    if not found then
      raise exception 'listing % not found', p_subject_id using errcode = 'P0002';
    end if;
    if v_listing.tier = 'B' then
      raise exception 'I-L4: Tier B listings can never carry a badge' using errcode = '23514';
    end if;
    update public.listings
       set verified_at = now(),
           verifier_id = p_assigned_to,
           verification_ref = v_ref,
           verification_expires_at = now() + make_interval(days => p_valid_for_days)
     where id = p_subject_id;
  end if;

  perform public.write_audit('issue_verification', 'verifications', v_id, jsonb_build_object(
    'subject_type', p_subject_type, 'subject_id', p_subject_id, 'verifier_id', p_assigned_to,
    'reference_no', v_ref, 'valid_for_days', p_valid_for_days));
  return v_id;
end $$;
