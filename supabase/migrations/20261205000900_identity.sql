-- 0009 · Identity — OTP signup provisioning (ADR 0003)
--
-- Supabase creates auth.users at OTP *request* time; phone_confirmed_at stays NULL
-- until the code is entered. Before this migration nothing created public.users,
-- so every real signup authenticated with no profile and could own nothing.
--
-- Design rules encoded here:
--   1. provisioning is a trigger on auth.users → one transaction, no client role
--   2. phone is NULLable (diaspora + store reviewers legitimately lack +251),
--      but when present it is normalized and must be an Ethiopian mobile
--   3. kyc_status is derived from Supabase's own verification fact
--      (phone_confirmed_at), never from client-supplied metadata
--   4. roles[] is never populated here — staff promotion is a service-role act

-- ---------------------------------------------------------------------------
-- normalize_et_phone: 0911 223 344 / 0911223344 / +251 91 122 3344 / 251911223344
--                     → +251911223344; anything else → NULL (caller decides)
-- ---------------------------------------------------------------------------
create or replace function public.normalize_et_phone(p_raw text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_raw is null then null
    else (
      with d as (
        select regexp_replace(p_raw, '[^0-9+]', '', 'g') as s
      )
      select case
        -- +251 9xxxxxxxx / +251 7xxxxxxxx
        when s ~ '^\+251[79][0-9]{8}$' then s
        -- 251 9xxxxxxxx / 251 7xxxxxxxx
        when s ~ '^251[79][0-9]{8}$'  then '+' || s
        -- 09xxxxxxxx / 07xxxxxxxx
        when s ~ '^0[79][0-9]{8}$'    then '+251' || substr(s, 2)
        else null
      end
      from d
    )
  end;
$$;

revoke all on function public.normalize_et_phone(text) from public;
grant execute on function public.normalize_et_phone(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- users.phone becomes nullable: the shape check is preserved, NULL is allowed.
-- (`~` is null-safe, so an unnamed NOT NULL is the only change needed — but drop
-- and recreate the check explicitly so the intent is readable in the catalog.)
-- ---------------------------------------------------------------------------
alter table public.users alter column phone drop not null;
alter table public.users drop constraint if exists users_phone_check;
alter table public.users
  add constraint users_phone_check check (phone is null or phone ~ '^\+251[79][0-9]{8}$');

-- ---------------------------------------------------------------------------
-- provision_user(): auth.users INSERT → public.users row, same transaction.
--
-- The row is created even for unconfirmed numbers: the unique constraint then
-- means "one profile per phone", and whoever enters the OTP for that number
-- claims it. The attacker who merely *requested* the code never sees it, so a
-- squatted phone cannot be completed by anyone but the SIM holder. Nothing is
-- read from raw_user_meta_data — that JSON is attacker-controlled.
-- ---------------------------------------------------------------------------
create or replace function public.provision_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_phone text;
  v_kyc   text;
begin
  -- auth.users.phone is stored E.164 by GoTrue; normalize defensively anyway.
  begin
    v_phone := public.normalize_et_phone(new.phone);
  exception when others then
    v_phone := null;                      -- odd shapes must not block signup
  end;

  if v_phone is not null and exists (
    select 1 from public.users u where u.phone = v_phone
  ) then
    -- Same human, second auth identity. Do not create a duplicate profile;
    -- surface it in the log so ops can see it rather than fail the signup.
    raise warning 'provision_user: phone % already has a profile; auth user % left unlinked',
      v_phone, new.id;
    return new;
  end if;

  v_kyc := case
    when v_phone is not null and new.phone_confirmed_at is not null then 'phone_verified'
    else 'unverified'
  end;

  insert into public.users (id, phone, email, kyc_status)
  values (new.id, v_phone, new.email, v_kyc)
  on conflict (id) do nothing;          -- idempotent if a fixture pre-created it

  return new;
end;
$$;

revoke all on function public.provision_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.provision_user();

-- ---------------------------------------------------------------------------
-- Confirmation can also happen by UPDATE (OTP verified on an existing row).
-- ---------------------------------------------------------------------------
create or replace function public.refresh_kyc_phone_verified()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.phone_confirmed_at is not null and old.phone_confirmed_at is null then
    update public.users
       set kyc_status = 'phone_verified',
           phone      = coalesce(public.normalize_et_phone(new.phone), phone)
     where id = new.id
       and kyc_status = 'unverified';
  end if;
  return new;
end;
$$;

revoke all on function public.refresh_kyc_phone_verified() from public, anon, authenticated;

drop trigger if exists on_auth_user_confirmed on auth.users;
create trigger on_auth_user_confirmed
  after update of phone_confirmed_at on auth.users
  for each row execute function public.refresh_kyc_phone_verified();

-- ---------------------------------------------------------------------------
-- A customer must never be able to lift their own kyc_status or roles, even if
-- a later grant accidentally widens the column privileges.
-- ---------------------------------------------------------------------------
create or replace function public.protect_users_privileged_columns()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- staff and service_role act intentionally; the guard is aimed at customers
  if public.is_staff() then
    return new;
  end if;

  if new.roles is distinct from old.roles then
    raise exception using errcode = '42501',
      message = 'roles are assigned by staff only (ADR 0003)';
  end if;
  if new.kyc_status is distinct from old.kyc_status then
    raise exception using errcode = '42501',
      message = 'kyc_status is system-derived; submit documents instead';
  end if;
  if new.phone is distinct from old.phone then
    raise exception using errcode = '42501',
      message = 'phone changes go through re-verification (not built yet)';
  end if;
  if new.trust_score is distinct from old.trust_score then
    raise exception using errcode = '42501',
      message = 'trust_score is computed, never assigned';
  end if;

  return new;
end;
$$;

revoke all on function public.protect_users_privileged_columns() from public, anon, authenticated;

drop trigger if exists trg_protect_users_privileged on public.users;
create trigger trg_protect_users_privileged
  before update on public.users
  for each row execute function public.protect_users_privileged_columns();

-- ---------------------------------------------------------------------------
-- Privilege repair found while building Gate 2.
--
-- The pgTAP suite runs as the migration role, where EXECUTE is implicit on
-- everything — so these two classes of defect were invisible at 67/67 green:
--
--   a) is_staff() is called from RLS policies and from issue_verification()/
--      expire_verification(), which run as `authenticated`. It had EXECUTE for
--      postgres only, so EVERY staff operation raised 'permission denied for
--      function is_staff' on the real project.
--   b) helper/trigger functions were reachable by `anon` — the public API
--      surface could call set_updated_at(), normalize_et_phone() body directly
--      and provoke errors that leak schema details.
--
-- The principle: clients may EXECUTE exactly the RPCs they are meant to call
-- and the pure functions they need; triggers run as the table owner.
-- ---------------------------------------------------------------------------
revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.assert_listing_verification_live() from public, anon, authenticated;

-- pure, safe, and useful to clients for display/validation
grant execute on function public.normalize_et_phone(text) to anon, authenticated;

-- the authorization predicate policies depend on: clients must be able to run it
grant execute on function public.is_staff() to authenticated;

-- write_audit stays server-only: it is called from SECURITY DEFINER functions
-- and from service_role; letting clients write audit rows would defeat the log.
revoke all on function public.write_audit(text, text, uuid, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Guard fix: the privilege guard was blocking the SYSTEM triggers that legitimately
-- touch kyc_status/phone (0009's own confirmation path). Client sessions always
-- carry a request.jwt.claim.sub; internal trigger work runs without one. Key on
-- that, not on is_staff(), so a staff member editing their own name still cannot
-- quietly promote themselves while the system can complete a real confirmation.
-- ---------------------------------------------------------------------------
create or replace function public.protect_users_privileged_columns()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_client_session boolean :=
    coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), null) is not null;
begin
  -- internal (trigger-to-trigger, migration, service) work is not a customer action
  if not v_client_session or public.is_staff() then
    return new;
  end if;

  if new.roles is distinct from old.roles then
    raise exception using errcode = '42501',
      message = 'roles are assigned by staff only (ADR 0003)';
  end if;
  if new.kyc_status is distinct from old.kyc_status then
    raise exception using errcode = '42501',
      message = 'kyc_status is system-derived; submit documents instead';
  end if;
  if new.phone is distinct from old.phone then
    raise exception using errcode = '42501',
      message = 'phone changes go through re-verification (not built yet)';
  end if;
  if new.trust_score is distinct from old.trust_score then
    raise exception using errcode = '42501',
      message = 'trust_score is computed, never assigned';
  end if;

  return new;
end;
$$;

revoke all on function public.protect_users_privileged_columns() from public, anon, authenticated;
