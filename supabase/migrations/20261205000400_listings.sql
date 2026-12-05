-- 0004 · listings — the D-001 two-tier model expressed as constraints, not convention.
--
-- Named invariants (see docs/db/invariants.md):
--   I-L1  d001_vertical_tier            rental/vehicle are Tier A; property_sale/general_goods are Tier B.
--   I-L2  property_requires_lease_years property listings must carry lease_years_remaining (state-owned land).
--   I-L3  tier_a_requires_verification  a Tier A listing cannot be active without a live, passed verification.
--   I-L4  tier_b_never_verified         a Tier B listing may never carry a verification_ref.
--   I-L5  active_requires_published_at  no active row without a publication timestamp.

create table public.listings (
  id                   uuid primary key default gen_random_uuid(),
  owner_id             uuid not null references public.users(id) on delete restrict,
  tier                 public.listing_tier not null,
  vertical             public.vertical not null,
  status               public.listing_status not null default 'draft',
  title_am             text not null check (char_length(title_am) between 1 and 140),
  title_en             text check (title_en is null or char_length(title_en) between 1 and 140),
  description_am       text,
  description_en       text,
  price_etb            numeric(14,2) check (price_etb is null or price_etb >= 0),
  sub_city_id          smallint references public.sub_cities(id),
  woreda               smallint check (woreda is null or woreda between 1 and 20),
  -- Ethiopia: land is state-owned; estates carry the remaining leasehold in years (99 residential, 60–80 commercial).
  lease_years_remaining smallint check (lease_years_remaining is null or lease_years_remaining between 0 and 99),
  location             geography(point, 4326),
  -- Pointer to the verification currently backing the badge. FK is added in 0005
  -- (circular reference, intentionally DEFERRABLE).
  verification_ref     uuid,
  published_at         timestamptz,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),

  constraint d001_vertical_tier check (
    (vertical in ('rental', 'vehicle') and tier = 'A')
    or (vertical in ('property_sale', 'general_goods') and tier = 'B')
  ),
  constraint property_requires_lease_years check (
    vertical in ('vehicle', 'general_goods') or lease_years_remaining is not null
  ),
  constraint tier_b_never_verified check (tier = 'A' or verification_ref is null),
  constraint tier_a_requires_verification check (
    tier = 'B' or status <> 'active' or verification_ref is not null
  ),
  constraint active_requires_published_at check (status <> 'active' or published_at is not null)
);

comment on constraint tier_a_requires_verification on public.listings is
  'I-L3: an active Tier A row must carry a verification_ref; row-level liveness is enforced by trigger trg_tier_a_requires_verification and by publish_listing().';

create index listings_active_idx   on public.listings (vertical, sub_city_id) where status = 'active';
create index listings_owner_idx    on public.listings (owner_id);
create index listings_title_trgm   on public.listings using gin (title_am gin_trgm_ops);

create trigger listings_set_updated_at
  before update on public.listings
  for each row execute function public.set_updated_at();
