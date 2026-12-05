-- 0008 · SECURITY DEFINER RPCs — the only write path to trust state (04 §3, A1/A5)
--
-- Phase 0 implements three of the six (!= doc A5's log_audit, which per the brief is write_audit):
--   write_audit          internal helper; one audit row per trust action, same transaction
--   issue_verification   staff-only; a passed verification + badge fields on the listing, atomically
--   expire_verification  staff/cron; passed → expired; suspends the affected active listing
--   publish_listing      owner; the only route to 'active'; Tier A requires a live verification
--
-- Deliberately absent until their phase: release_escrow_tranche (Phase 2), compute_trust_score (Gate 7).

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null
     and exists (select 1 from public.users u
                 where u.id = auth.uid() and u.roles && array['ops', 'verifier', 'admin']);
$$;

-- Doc A5 names this log_audit; the build brief names it write_audit and wins on naming.
create or replace function public.write_audit(
  p_action text, p_entity_type text, p_entity_id uuid, p_detail jsonb default '{}'::jsonb
) returns void language sql security definer set search_path = '' as $$
  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, detail)
  values (
    auth.uid(),
    coalesce((nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'), 'system'),
    p_action, p_entity_type, p_entity_id, coalesce(p_detail, '{}'::jsonb)
  );
$$;

-- ── issue_verification ───────────────────────────────────────────────────────
-- One transaction: verification row (passed, attributed, dated, referenced),
-- badge fields on the listing, audit row. Refuses (42501) non-staff, (23505) when a
-- live verification already exists for the subject, (22023) out-of-range validity.
create or replace function public.issue_verification(
  p_subject_type    text,
  p_subject_id      uuid,
  p_type            public.verification_type,
  p_assigned_to     uuid,
  p_checklist       jsonb,
  p_limitations     jsonb,
  p_valid_for_days  integer,
  p_report_url      text default null,
  p_cost_etb        numeric default null
) returns uuid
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
    -- Badge fields are written here, inside the definer function; clients cannot.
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

-- ── expire_verification ─────────────────────────────────────────────────────
-- Staff or pg_cron. D-003: an active Tier A listing whose badge lapses moves to
-- 'expired' (doc 04's status enum), never left live behind a stale badge, and its
-- badge fields are cleared. Re-verification + publish_listing brings it back.
create or replace function public.expire_verification(p_verification_id uuid default null)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_row record; n integer := 0;
begin
  if auth.uid() is not null and not public.is_staff() then
    raise exception 'not authorized' using errcode = '42501';
  end if;

  for v_row in
    select id, subject_type, subject_id, reference_no
      from public.verifications
     where status = 'passed' and expires_at <= now()
       and (p_verification_id is null or id = p_verification_id)
  loop
    update public.verifications set status = 'expired' where id = v_row.id;

    if v_row.subject_type = 'listing' then
      update public.listings
         set status = case when status = 'active' then 'expired' else status end,
             verified_at = null, verifier_id = null,
             verification_ref = null, verification_expires_at = null
       where id = v_row.subject_id
         and verification_ref = v_row.reference_no;
      perform public.write_audit('expire_verification', 'verifications', v_row.id,
        jsonb_build_object('listing_id', v_row.subject_id, 'reference_no', v_row.reference_no));
    else
      perform public.write_audit('expire_verification', 'verifications', v_row.id,
        jsonb_build_object('subject_type', v_row.subject_type, 'subject_id', v_row.subject_id));
    end if;
    n := n + 1;
  end loop;
  return n;
end $$;

-- ── publish_listing ─────────────────────────────────────────────────────────
create or replace function public.publish_listing(p_listing_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare v_listing record;
begin
  select * into v_listing from public.listings where id = p_listing_id for update;
  if not found then raise exception 'listing % not found', p_listing_id using errcode = 'P0002'; end if;
  if v_listing.owner_id <> auth.uid() then
    raise exception 'not authorized: only the owner may publish' using errcode = '42501';
  end if;
  if v_listing.status not in ('draft', 'pending_verification', 'paused', 'expired') then
    raise exception 'cannot publish a listing in status %', v_listing.status using errcode = '22023';
  end if;
  if v_listing.tier = 'A' and not exists (
      select 1 from public.verifications
       where subject_type = 'listing' and subject_id = p_listing_id
         and status = 'passed' and expires_at > now()) then
    raise exception 'I-L3: Tier A listing % has no live verification; request verification first', p_listing_id
      using errcode = '23514';
  end if;
  update public.listings
     set status = 'active', published_at = coalesce(published_at, now())
   where id = p_listing_id;
  perform public.write_audit('publish_listing', 'listings', p_listing_id,
    jsonb_build_object('tier', v_listing.tier));
end $$;

revoke all on function public.is_staff() from public, anon;
revoke all on function public.write_audit(text, text, uuid, jsonb) from public, anon, authenticated;
revoke all on function public.issue_verification(text, uuid, public.verification_type, uuid, jsonb, jsonb, integer, text, numeric) from public, anon;
revoke all on function public.expire_verification(uuid) from public, anon;
revoke all on function public.publish_listing(uuid) from public, anon;

grant execute on function public.issue_verification(text, uuid, public.verification_type, uuid, jsonb, jsonb, integer, text, numeric) to authenticated;
grant execute on function public.expire_verification(uuid) to authenticated;
grant execute on function public.publish_listing(uuid) to authenticated;
