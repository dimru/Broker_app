-- 0007 · RLS — default deny; authorization is the database's job (04 §3, A1)
--   users          read/update own profile only
--   listings       public reads active; owners read/edit their own; never self-activate
--   verifications  public reads passed evidence only; NO client write grants at all
--   audit_log      zero policies (service_role only); ledger same

alter table public.users         enable row level security;
alter table public.listings      enable row level security;
alter table public.verifications enable row level security;
alter table public.audit_log     enable row level security;
alter table public.ledger_entries enable row level security;

create policy users_select_own on public.users for select to authenticated
  using (id = auth.uid());
create policy users_update_own on public.users for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

create policy listings_public_active on public.listings for select to anon, authenticated
  using (status = 'active');
create policy listings_owner_read on public.listings for select to authenticated
  using (owner_id = auth.uid());
create policy listings_owner_insert on public.listings for insert to authenticated
  with check (owner_id = auth.uid() and status in ('draft', 'pending_verification'));
-- Owners may edit content and move between non-live states; 'active' is publish_listing's
-- job, and badge fields are protected by trg_protect_badge_fields.
create policy listings_owner_update on public.listings for update to authenticated
  using (owner_id = auth.uid())
  with check (owner_id = auth.uid() and status <> 'active');
create policy listings_owner_delete on public.listings for delete to authenticated
  using (owner_id = auth.uid() and status in ('draft', 'pending_verification'));

create policy verifications_public_evidence on public.verifications for select to anon, authenticated
  using (status = 'passed');
create policy verifications_owner_read on public.verifications for select to authenticated
  using (subject_type = 'listing' and exists (
    select 1 from public.listings l
    where l.id = verifications.subject_id and l.owner_id = auth.uid()));

-- privileges: RLS filters rows, grants gate verbs
revoke all on public.verifications from anon, authenticated;
grant select on public.verifications to anon, authenticated;
-- deliberately no INSERT/UPDATE/DELETE grant on verifications

revoke all on public.audit_log, public.ledger_entries from anon, authenticated;
grant select on public.audit_log, public.ledger_entries to service_role;

revoke all on public.listings from anon;
grant select on public.listings to anon;
grant select, insert, update, delete on public.listings to authenticated;

revoke insert, update, delete on public.users from anon, authenticated;
grant select on public.users to authenticated;
grant update (name, lang) on public.users to authenticated;
