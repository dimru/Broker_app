-- Local-testing shim: recreates the slice of Supabase's environment our migrations
-- depend on (auth schema, auth.uid(), role names) so the full migration set and
-- pgTAP suite run against real Postgres 17 outside the Supabase platform.
-- The auth.uid() implementation mirrors Supabase's own: JWT claims from request
-- settings, never a trusted function argument.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin noinherit;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin noinherit;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role nologin noinherit bypassrls;
  end if;
end $$;

create schema if not exists auth;

-- Mirrors the GoTrue columns our migrations actually touch. phone_confirmed_at
-- is NULL at OTP *request* time and set only when the code is entered — the
-- identity layer (0009) depends on that distinction, so the shim must have it.
create table if not exists auth.users (
  id                 uuid primary key default gen_random_uuid(),
  phone              text unique,
  phone_confirmed_at timestamptz,
  email              text unique,
  email_confirmed_at timestamptz,
  raw_app_meta_data  jsonb not null default '{}'::jsonb,
  raw_user_meta_data jsonb not null default '{}'::jsonb,
  created_at         timestamptz not null default now()
);

create or replace function auth.uid()
returns uuid
language sql
stable
as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.sub', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')
  )::uuid;
$$;

grant usage on schema auth to anon, authenticated, service_role;
grant select on auth.users to service_role;
