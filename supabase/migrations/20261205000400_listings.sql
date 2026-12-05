-- 0004 · listings — 04 §5.1 verbatim, plus the brief's typed lease column.
--
-- Named invariants:
--   I-L1 d001_vertical_tier            rental/vehicle ⇒ Tier A; sale/goods ⇒ Tier B
--   I-L2 property_requires_lease_years lease_years_remaining is a typed integer (brief §2.2)
--   I-L3 tier_a_requires_verification  active Tier A needs live, attributable verification
--   I-L4 tier_b_never_verified         Tier B rows carry no badge fields, ever
--   I-L5 active_requires_published_at
--   I-L6 badge_fields_verify_first     expires_at > verified_at when both present
--
-- Deviation from doc 04 §5.1 (reported, not silent): the doc's CHECK embeds now().
-- Postgres allows now() in CHECK but evaluates it only on write, and a pg_dump/restore
-- of an expired-but-active row would then fail validation. We keep the structural parts
-- in the CHECK and enforce liveness (verification_expires_at > now()) in the trigger
-- trg_live_verification, which fires on the same insert/update paths.

create table public.listings (
  id                      uuid primary key default gen_random_uuid(),
  vertical                public.vertical not null,
  tier                    public.trust_tier not null default 'B',
  status                  public.listing_status not null default 'draft',
  owner_id                uuid not null references public.users(id) on delete restrict,
  org_id                  uuid,
  title                   text not null check (char_length(title) between 1 and 140),
  description             text,
  price_etb               numeric(14,2) not null check (price_etb >= 0),
  sub_city                text not null,
  geo                     geography(Point, 4326),
  attributes              jsonb not null default '{}'::jsonb,
  lease_years_remaining   smallint check (lease_years_remaining is null or lease_years_remaining between 0 and 99),
  search_vector           tsvector generated always as (
                            to_tsvector('simple',
                              coalesce(title, '') || ' ' ||
                              coalesce(description, '') || ' ' ||
                              coalesce(attributes->>'searchable', ''))
                          ) stored,
  verified_at             timestamptz,
  verifier_id             uuid references public.users(id) on delete restrict,
  verification_ref        text,
  verification_expires_at timestamptz,
  views                   integer not null default 0,
  published_at            timestamptz,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),

  constraint d001_vertical_tier check (
    (vertical in ('rental', 'vehicle') and tier = 'A')
    or (vertical in ('sale', 'goods') and tier = 'B')
  ),
  constraint property_requires_lease_years check (
    vertical not in ('rental', 'sale') or lease_years_remaining is not null
  ),
  constraint tier_b_never_verified check (
    tier = 'A' or (
      verified_at is null and verifier_id is null
      and verification_ref is null and verification_expires_at is null
    )
  ),
  constraint tier_a_requires_verification check (
    tier = 'B' or status <> 'active' or (
      verified_at is not null and verifier_id is not null
      and verification_ref is not null and verification_expires_at is not null
    )
  ),
  constraint active_requires_published_at check (status <> 'active' or published_at is not null),
  constraint badge_fields_verify_first check (
    verification_expires_at is null or verified_at is null
    or verification_expires_at > verified_at
  )
);

create index listings_search_idx on public.listings using gin (search_vector);
create index listings_geo_idx    on public.listings using gist (geo);
create index listings_browse_idx on public.listings (vertical, sub_city, status, published_at desc)
  where status = 'active';
create index listings_trgm_idx   on public.listings using gin (title gin_trgm_ops);
create index listings_owner_idx  on public.listings (owner_id);

create trigger listings_set_updated_at
  before update on public.listings
  for each row execute function public.set_updated_at();
