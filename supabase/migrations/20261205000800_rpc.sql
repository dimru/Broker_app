-- 0008 · SECURITY DEFINER RPCs — the only write path to trust state (§2.3)
--
-- Implemented in Phase 0 (listings + verifications only, per §10):
--   write_audit          internal helper; one audit row per trust action, same transaction.
--   issue_verification   staff-only; creates a passed verification with evidence + ref + expiry.
--   expire_verification  staff/cron; transitions stale passed → expired; suspends affected listings.
--   publish_listing      owner; the only route to status='active'; Tier A requires a live verification.
--
-- Deferred by design, not forgotten (named in docs/db/invariants.md):
--   release_escrow_tranche — Phase 2 (ESCROW_ENABLED=false)
--   compute_trust_score    — Gate 7

create or replace function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
     and exists (
       select 1 from public.staff_members s
       where s.user_id = auth.uid() and s.active
     );
$$;

create or replace function public.write_audit(
  p_action      text,
  p_entity_type text,
  p_entity_id   uuid,
  p_detail      jsonb default '{}'::jsonb
) returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.audit_log (actor_id, actor_role, action, entity_type, entity_id, detail)
  values (
    auth.uid(),
    coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', 'system'),
    p_action,
    p_entity_type,
    p_entity_id,
    coalesce(p_detail, '{}'::jsonb)
  );
$$;

-- ── issue_verification ───────────────────────────────────────────────────────
-- Invariants enforced inside: staff caller (42501), known active verifier,
-- valid_for_days in 1..365, I-V3 (refuses while a live verification exists,
-- auto-expires stale passed rows first), audit row in the same transaction.
create or replace function public.issue_verification(
  p_listing_id    uuid,
  p_verifier_id   uuid,
  p_checklist     jsonb,
  p_limitations   jsonb,
  p_valid_for_days integer,
  p_source        text default 'physical_inspection',
  p_report_url    text default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_listing  record;
  v_verifier record;
  v_id  uuid := gen_random_uuid();
  v_ref text;
begin
  if not public.is_staff() then
    raise exception 'not authorized: verifications are issued by ops staff only'
      using errcode = '42501';
  end if;
  if p_valid_for_days is null or p_valid_for_days < 1 or p_valid_for_days > 365 then
    raise exception 'p_valid_for_days must be between 1 and 365 (got %)', p_valid_for_days
      using errcode = '22023';
  end if;

  select * into v_listing from public.listings where id = p_listing_id;
  if not found then
    raise exception 'listing % not found', p_listing_id using errcode = 'P0002';
  end if;

  select * into v_verifier from public.ops_verifiers where id = p_verifier_id and active;
  if not found then
    raise exception 'verifier % not found or inactive', p_verifier_id using errcode = 'P0002';
  end if;

  if exists (
    select 1 from public.verifications
    where listing_id = p_listing_id and state = 'passed' and expires_at > now()
  ) then
    raise exception 'I-V3: listing % already has a live verification; expire it before re-issuing', p_listing_id
      using errcode = '23505';
  end if;

  update public.verifications
     set state = 'expired'
   where listing_id = p_listing_id and state = 'passed' and expires_at <= now();

  v_ref := 'VRF-' || to_char(now(), 'YYYY') || '-' ||
           lpad(nextval('public.verification_ref_seq')::text, 6, '0');

  insert into public.verifications (
    id, listing_id, state, verifier_id, verifier_name_snapshot, reference_no,
    checklist, limitations_list, report_url, source, verified_at, expires_at
  ) values (
    v_id, p_listing_id, 'passed', p_verifier_id, v_verifier.full_name, v_ref,
    coalesce(p_checklist, '[]'::jsonb), coalesce(p_limitations, '[]'::jsonb),
    p_report_url, p_source, now(), now() + make_interval(days => p_valid_for_days)
  );

  -- Renewal of an already-active listing: repoint the badge atomically.
  -- The listings trigger re-validates liveness on this update.
  if v_listing.status = 'active' then
    update public.listings set verification_ref = v_id where id = p_listing_id;
  end if;

  perform public.write_audit(
    'issue_verification', 'verifications', v_id,
    jsonb_build_object(
      'listing_id', p_listing_id,
      'verifier_id', p_verifier_id,
      'verifier_name', v_verifier.full_name,
      'reference_no', v_ref,
      'valid_for_days', p_valid_for_days,
      'source', p_source
    )
  );

  return v_id;
end $$;

-- ── expire_verification ─────────────────────────────────────────────────────
-- Callable by staff or by pg_cron (no JWT → auth.uid() is null).
-- Product decision D-003: when a live verification lapses, an active Tier A
-- listing is suspended, not left on the market behind a stale badge.
create or replace function public.expire_verification(p_verification_id uuid default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row record;
  n integer := 0;
begin
  if auth.uid() is not null and not public.is_staff() then
    raise exception 'not authorized' using errcode = '42501';
  end if;

  for v_row in
    select id, listing_id
      from public.verifications
     where state = 'passed'
       and expires_at <= now()
       and (p_verification_id is null or id = p_verification_id)
  loop
    update public.verifications set state = 'expired' where id = v_row.id;

    update public.listings
       set status = 'suspended'
     where id = v_row.listing_id
       and status = 'active'
       and verification_ref = v_row.id;

    perform public.write_audit(
      'expire_verification', 'verifications', v_row.id,
      jsonb_build_object('listing_id', v_row.listing_id)
    );
    n := n + 1;
  end loop;

  return n;
end $$;

-- ── publish_listing ─────────────────────────────────────────────────────────
-- The only route to status='active'. Tier A additionally requires a live,
-- passed verification; I-L3 is re-checked by the listings trigger inside this
-- same transaction.
create or replace function public.publish_listing(p_listing_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_listing record;
  v_ref uuid;
begin
  select * into v_listing from public.listings where id = p_listing_id for update;
  if not found then
    raise exception 'listing % not found', p_listing_id using errcode = 'P0002';
  end if;
  if v_listing.owner_id <> auth.uid() then
    raise exception 'not authorized: only the owner may publish' using errcode = '42501';
  end if;
  if v_listing.status not in ('draft', 'pending_verification', 'suspended') then
    raise exception 'cannot publish a listing in status %', v_listing.status
      using errcode = '22023';
  end if;

  if v_listing.tier = 'A' then
    select id into v_ref
      from public.verifications
     where listing_id = p_listing_id and state = 'passed' and expires_at > now()
     limit 1;
    if v_ref is null then
      raise exception 'I-L3: Tier A listing % has no live verification; request verification first', p_listing_id
        using errcode = '23514';
    end if;
  end if;

  update public.listings
     set status = 'active',
         published_at = coalesce(published_at, now()),
         verification_ref = v_ref
   where id = p_listing_id;

  perform public.write_audit(
    'publish_listing', 'listings', p_listing_id,
    jsonb_build_object('tier', v_listing.tier, 'verification_ref', v_ref)
  );
end $$;

-- ── execute grants: minimum surface ─────────────────────────────────────────
revoke all on function public.is_staff() from public, anon;
revoke all on function public.write_audit(text, text, uuid, jsonb) from public, anon, authenticated;
revoke all on function public.issue_verification(uuid, uuid, jsonb, jsonb, integer, text, text) from public, anon;
revoke all on function public.expire_verification(uuid) from public, anon;
revoke all on function public.publish_listing(uuid) from public, anon;

grant execute on function public.issue_verification(uuid, uuid, jsonb, jsonb, integer, text, text) to authenticated;
grant execute on function public.expire_verification(uuid) to authenticated;
grant execute on function public.publish_listing(uuid) to authenticated;

-- RLS on the new table
alter table public.staff_members enable row level security;
revoke all on public.staff_members from anon, authenticated;
grant select on public.staff_members to service_role;
