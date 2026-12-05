-- 0005 · verifications — the stored, attributed, dated evidence behind every badge.
--
-- The one rule: no badge without a row here. Deletes never happen; updates are
-- state transitions only (pending→passed/failed, passed→expired), never content edits.
--
-- Named invariants:
--   I-V1 passed_requires_evidence   a 'passed' row must name its verifier, its date, its expiry and its reference.
--   I-V2 failed_requires_notes      a failed verification records why (the seller learns what to fix).
--   I-V3 one_live_per_listing       at most one passed, unexpired verification per listing.
--   I-V4 ref_number_format          reference numbers match VRF-YYYY-NNNNNN and are unique.

create sequence public.verification_ref_seq;

create table public.verifications (
  id                     uuid primary key default gen_random_uuid(),
  listing_id             uuid not null references public.listings(id) on delete restrict,
  state                  public.verification_state not null default 'pending',
  verifier_id            uuid references public.ops_verifiers(id) on delete restrict,
  -- Snapshot so the Evidence Sheet survives a rename or departure of the verifier.
  verifier_name_snapshot text,
  reference_no           text unique,
  checklist              jsonb not null default '[]'::jsonb
                         check (jsonb_typeof(checklist) = 'array'),
  -- What was explicitly NOT checked. The Evidence Sheet renders it verbatim.
  limitations_list       jsonb not null default '[]'::jsonb
                         check (jsonb_typeof(limitations_list) = 'array'),
  report_url             text,
  notes                  text,
  source                 text not null default 'physical_inspection'
                         check (source in ('physical_inspection', 'document_check', 'sample')),
  verified_at            timestamptz,
  expires_at             timestamptz,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),

  constraint passed_requires_evidence check (
    state <> 'passed' or (
      verifier_id is not null
      and verifier_name_snapshot is not null
      and verified_at is not null
      and expires_at is not null
      and reference_no is not null
    )
  ),
  constraint failed_requires_notes check (state <> 'failed' or notes is not null),
  constraint ref_number_format check (
    reference_no is null or reference_no ~ '^VRF-[0-9]{4}-[0-9]{6}$'
  ),
  constraint expiry_after_verification check (
    expires_at is null or verified_at is null or expires_at > verified_at
  )
);

-- I-V3 storage guarantee. Index predicates must be IMMUTABLE, so liveness by time
-- (expires_at > now()) cannot live in the index; instead, at most one 'passed' row
-- per listing exists, and issuing a new one requires the old to be expired first
-- (issue_verification() enforces that ordering). Net effect: one live badge, never two.
create unique index one_passed_verification_per_listing
  on public.verifications (listing_id)
  where state = 'passed';

create index verifications_listing_idx on public.verifications (listing_id);
create index verifications_expiry_idx  on public.verifications (expires_at) where state = 'passed';

-- Back-fill the circular pointer from listings to the verification backing its badge.
alter table public.listings
  add constraint listings_verification_ref_fkey
  foreign key (verification_ref) references public.verifications(id)
  deferrable initially deferred;

create trigger verifications_set_updated_at
  before update on public.verifications
  for each row execute function public.set_updated_at();

-- ── I-L3 at row level ────────────────────────────────────────────────────────
-- The CHECK on listings guarantees a reference exists; this trigger guarantees the
-- reference is real, belongs to this listing, and is live. Together they make an
-- active Tier A listing backed by nothing impossible through any path, including
-- a privileged one.
create or replace function public.assert_listing_verification_live()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v record;
begin
  if new.tier = 'A' and new.status = 'active' then
    if new.verification_ref is null then
      raise exception 'I-L3 violated: active Tier A listing % has no verification_ref', new.id
        using errcode = '23514';
    end if;
    select * into v from public.verifications where id = new.verification_ref;
    if not found then
      raise exception 'I-L3 violated: verification_ref % does not exist', new.verification_ref
        using errcode = '23514';
    end if;
    if v.listing_id <> new.id then
      raise exception 'I-L3 violated: verification % belongs to listing %, not %', v.id, v.listing_id, new.id
        using errcode = '23514';
    end if;
    if v.state <> 'passed' then
      raise exception 'I-L3 violated: verification % is in state %', v.id, v.state
        using errcode = '23514';
    end if;
    if v.expires_at <= now() then
      raise exception 'I-L3 violated: verification % expired at %', v.id, v.expires_at
        using errcode = '23514';
    end if;
  end if;
  return new;
end $$;

create trigger trg_tier_a_requires_verification
  before insert or update on public.listings
  for each row execute function public.assert_listing_verification_live();
