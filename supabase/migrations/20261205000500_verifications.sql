-- 0005 · verifications — 04 §5.2 (polymorphic subject, SLA, named human, limitations).
--
-- Named invariants:
--   I-V1 passed_requires_evidence   passed ⇒ named verifier + snapshot + performed_at + expires_at + reference_no
--   I-V2 failed_requires_findings   failed ⇒ a checklist or a report (the seller learns what failed)
--   I-V3 one_live_per_subject       at most one passed, unexpired verification per (subject_type, subject_id)
--   I-V4 ref_number_format          reference numbers match VRF-YYYY-NNNNNN and are unique

create sequence public.verification_ref_seq;

create table public.verifications (
  id                       uuid primary key default gen_random_uuid(),
  subject_type             text not null check (subject_type in ('listing', 'property', 'vehicle', 'agent', 'org', 'user')),
  subject_id               uuid not null,
  type                     public.verification_type not null,
  status                   public.verification_status not null default 'requested',
  assigned_to              uuid references public.users(id) on delete restrict,   -- the named human on the badge
  assigned_to_name_snapshot text,                                                  -- survives rename/departure
  report_url               text,
  reference_no             text unique check (reference_no is null or reference_no ~ '^VRF-[0-9]{4}-[0-9]{6}$'),
  checklist                jsonb not null default '[]'::jsonb check (jsonb_typeof(checklist) = 'array'),
  limitations              jsonb not null default '[]'::jsonb check (jsonb_typeof(limitations) = 'array'),
  cost_etb                 numeric(12,2) check (cost_etb is null or cost_etb >= 0),
  sla_due_at               timestamptz not null,
  performed_at             timestamptz,
  expires_at               timestamptz,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),

  constraint passed_requires_evidence check (
    status <> 'passed' or (
      assigned_to is not null
      and assigned_to_name_snapshot is not null
      and performed_at is not null
      and expires_at is not null
      and reference_no is not null
    )
  ),
  constraint failed_requires_findings check (
    status <> 'failed' or jsonb_array_length(checklist) > 0 or report_url is not null
  ),
  constraint expiry_after_verification check (
    expires_at is null or performed_at is null or expires_at > performed_at
  )
);

-- I-V3 storage guarantee: index predicates cannot call now(); the liveness half is
-- enforced by issue_verification() which expires stale rows before inserting.
create unique index one_passed_verification_per_subject
  on public.verifications (subject_type, subject_id)
  where status = 'passed';

create index verifications_subject_idx on public.verifications (subject_type, subject_id, created_at desc);
create index verifications_queue_idx   on public.verifications (status, sla_due_at)
  where status in ('requested', 'queued', 'in_progress');
create index verifications_expiry_idx  on public.verifications (expires_at) where status = 'passed';

create trigger verifications_set_updated_at
  before update on public.verifications
  for each row execute function public.set_updated_at();

-- ── I-L3 at row level + badge-field protection ───────────────────────────────
-- Fires on every listing insert/update. For an active Tier A row it requires the
-- badge fields AND a matching passed verification row that has not lapsed.
create or replace function public.assert_listing_verification_live()
returns trigger language plpgsql set search_path = '' as $$
declare v record;
begin
  if new.tier = 'A' and new.status = 'active' then
    if new.verification_ref is null or new.verified_at is null
       or new.verifier_id is null or new.verification_expires_at is null then
      raise exception 'I-L3 violated: active Tier A listing % is missing badge fields', new.id
        using errcode = '23514';
    end if;
    if new.verification_expires_at <= now() then
      raise exception 'I-L3 violated: badge on listing % expired at %', new.id, new.verification_expires_at
        using errcode = '23514';
    end if;
    select * into v from public.verifications
      where subject_type = 'listing' and subject_id = new.id
        and reference_no = new.verification_ref
        and status = 'passed' and expires_at > now();
    if not found then
      raise exception 'I-L3 violated: no live passed verification % for listing %', new.verification_ref, new.id
        using errcode = '23514';
    end if;
  end if;
  return new;
end $$;

create trigger trg_live_verification
  before insert or update on public.listings
  for each row execute function public.assert_listing_verification_live();

-- Badge fields are written only by the SECURITY DEFINER verification functions
-- (which run as postgres). A direct UPDATE from anon/authenticated cannot touch them.
create or replace function public.protect_badge_fields()
returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user in ('anon', 'authenticated') and (
    new.verified_at is distinct from old.verified_at
    or new.verifier_id is distinct from old.verifier_id
    or new.verification_ref is distinct from old.verification_ref
    or new.verification_expires_at is distinct from old.verification_expires_at
  ) then
    raise exception 'badge fields are written by verification functions only'
      using errcode = '42501';
  end if;
  return new;
end $$;

create trigger trg_protect_badge_fields
  before update on public.listings
  for each row execute function public.protect_badge_fields();
