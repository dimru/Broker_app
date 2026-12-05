-- 0002 · core types + users — aligned to 04-technical-architecture.md §5 and 02-product-spec.md §6
-- (Doc wins over the brief where they differ; see docs/db/spec-alignment.md)

create type public.vertical as enum ('rental', 'sale', 'vehicle', 'goods');
create type public.trust_tier as enum ('A', 'B');
create type public.listing_status as enum
  ('draft', 'pending_verification', 'active', 'paused', 'sold', 'expired', 'removed');
create type public.verification_type as enum
  ('id', 'agent_licence', 'title_search', 'condition_report', 'vehicle_inspection', 'business');
create type public.verification_status as enum
  ('requested', 'queued', 'in_progress', 'passed', 'failed', 'expired', 'revoked');

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at := now(); return new; end $$;

-- Profile mirror of auth.users. Phone only in canonical Ethiopian E.164 (+2519…/+2517…).
-- roles[] carries staff designations (ops, verifier, admin) — doc 02 §6 users.role[].
create table public.users (
  id          uuid primary key references auth.users(id) on delete cascade,
  phone       text not null unique check (phone ~ '^\+251[79][0-9]{8}$'),
  email       text unique,
  name        text,
  lang        text not null default 'am' check (lang in ('am', 'en', 'om', 'ti')),
  roles       text[] not null default '{}'::text[],
  kyc_status  text not null default 'unverified'
              check (kyc_status in ('unverified', 'phone_verified', 'id_submitted', 'verified', 'rejected')),
  trust_score numeric(5,2),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create trigger users_set_updated_at
  before update on public.users
  for each row execute function public.set_updated_at();
