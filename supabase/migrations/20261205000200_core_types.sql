-- 0002 · core types, profiles, staff directory
-- Trust-critical enums are closed sets. Migrations may extend them; the app may not.

create type public.listing_tier      as enum ('A', 'B');
create type public.vertical          as enum ('rental', 'vehicle', 'property_sale', 'general_goods');
create type public.listing_status    as enum ('draft', 'pending_verification', 'active', 'suspended', 'closed');
create type public.kyc_state         as enum ('unverified', 'phone_verified', 'id_submitted', 'verified', 'rejected');
create type public.verification_state as enum ('pending', 'passed', 'failed', 'expired', 'revoked');

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- Profile mirror of auth.users. Phone is E.164, Ethiopian mobile numbers only
-- (09…, +2519…, 2519… are normalised to +2519… before insert; parsing lives in
-- Gate 2 code, the database only ever stores the canonical form).
create table public.users (
  id                 uuid primary key references auth.users(id) on delete cascade,
  phone_e164         text not null unique
                     check (phone_e164 ~ '^\+251[79][0-9]{8}$'),
  display_name       text,
  preferred_language text not null default 'am'
                     check (preferred_language in ('am', 'en')),
  kyc_status         public.kyc_state not null default 'unverified',
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);

comment on table public.users is 'Profile mirror of auth.users; phone stored only in canonical E.164.';

create trigger users_set_updated_at
  before update on public.users
  for each row execute function public.set_updated_at();

-- Named staff who perform physical verification. A verification row snapshots
-- the name at issuance; this table is the live directory.
create table public.ops_verifiers (
  id          uuid primary key default gen_random_uuid(),
  full_name   text not null check (length(trim(full_name)) > 0),
  role        text not null check (role in ('lawyer', 'surveyor', 'vehicle_inspector', 'ops_lead')),
  licence_ref text,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

-- Staff directory: the only principals allowed to call issue_verification().
-- No client policies — read and write via service_role / SECURITY DEFINER only.
create table public.staff_members (
  user_id    uuid primary key references public.users(id) on delete restrict,
  role       text not null check (role in ('ops_lead', 'verifier_admin', 'moderator')),
  active     boolean not null default true,
  created_at timestamptz not null default now()
);
