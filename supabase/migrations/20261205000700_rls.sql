-- 0007 · RLS — default deny everywhere. Authorization is the database's job (§2.3).
--
-- Table-by-table intent:
--   users            read own row; update own display_name/preferred_language only.
--   sub_cities       public read (reference data).
--   ops_verifiers    public read of the directory; no client writes.
--   listings         public sees active; owners see their own; owners may draft/pend/close,
--                    may NEVER self-activate (publish_listing RPC is the only route).
--   verifications    public sees evidence; NO client write policy exists at all.
--   audit_log        no client SELECT; service_role only. No write policy, ever.

alter table public.users         enable row level security;
alter table public.sub_cities    enable row level security;
alter table public.ops_verifiers enable row level security;
alter table public.listings      enable row level security;
alter table public.verifications enable row level security;
alter table public.audit_log     enable row level security;
alter table public.ledger_entries enable row level security;

-- users
create policy users_select_own on public.users
  for select to authenticated
  using (id = auth.uid());

create policy users_update_own on public.users
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- sub_cities (reference data)
create policy sub_cities_public_read on public.sub_cities
  for select to anon, authenticated using (true);

-- ops_verifiers (public directory — names back Evidence Sheets)
create policy ops_verifiers_public_read on public.ops_verifiers
  for select to anon, authenticated using (true);

-- listings
create policy listings_public_active on public.listings
  for select to anon, authenticated
  using (status = 'active');

create policy listings_owner_read on public.listings
  for select to authenticated
  using (owner_id = auth.uid());

create policy listings_owner_insert on public.listings
  for insert to authenticated
  with check (
    owner_id = auth.uid()
    and status in ('draft', 'pending_verification')
    and verification_ref is null
  );

-- Owners may edit drafts and pending rows, and close listings. They cannot move a row
-- to 'active' (that is publish_listing's job) and cannot touch verification_ref.
create policy listings_owner_update on public.listings
  for update to authenticated
  using (owner_id = auth.uid())
  with check (
    owner_id = auth.uid()
    and status in ('draft', 'pending_verification', 'closed')
    and verification_ref is null
  );

create policy listings_owner_delete on public.listings
  for delete to authenticated
  using (owner_id = auth.uid() and status in ('draft', 'pending_verification'));

-- verifications: SELECT only, and only evidence that is meant to be public.
-- A passed verification is public forever (Evidence Sheets must not rot);
-- anything else is visible only to staff via service_role.
create policy verifications_public_evidence on public.verifications
  for select to anon, authenticated
  using (state = 'passed');

create policy verifications_owner_read on public.verifications
  for select to authenticated
  using (exists (
    select 1 from public.listings l
    where l.id = verifications.listing_id and l.owner_id = auth.uid()
  ));

-- audit_log + ledger_entries: zero policies = deny all to clients. service_role bypasses RLS.

-- ── table privileges (RLS filters rows; grants gate verbs) ──────────────────
revoke all on public.verifications from anon, authenticated;
grant select on public.verifications to anon, authenticated;
-- deliberately NO insert/update/delete grant on verifications.

revoke all on public.audit_log, public.ledger_entries from anon, authenticated;
grant select on public.audit_log, public.ledger_entries to service_role;

revoke all on public.listings from anon;
grant select on public.listings to anon;
grant select, insert, update, delete on public.listings to authenticated;

revoke insert, update, delete on public.users from anon, authenticated;
grant select on public.users to authenticated;
grant update (display_name, preferred_language) on public.users to authenticated;

revoke insert, update, delete on public.ops_verifiers from anon, authenticated;
