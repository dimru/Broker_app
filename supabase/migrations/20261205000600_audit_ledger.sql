-- 0006 · append-only audit log + escrow ledger skeleton
--
-- audit_log: every trust-critical action lands here in the same transaction (property
-- of being written inside the SECURITY DEFINER functions). Rows can never be updated
-- or deleted — ON UPDATE/DO DELETE DO INSTEAD NOTHING, as mandated in §6.
--
-- ledger_entries: double-entry skeleton. Escrow is Phase 2 (ESCROW_ENABLED=false);
-- the table exists now so that no later migration has to reshape it under load.
-- Same append-only rules.

create table public.audit_log (
  id          bigint generated always as identity primary key,
  at          timestamptz not null default now(),
  actor_id    uuid,
  actor_role  text,
  action      text not null,
  entity_type text not null,
  entity_id   uuid,
  detail      jsonb not null default '{}'::jsonb
);

create index audit_log_entity_idx on public.audit_log (entity_type, entity_id, at desc);
create index audit_log_action_idx on public.audit_log (action, at desc);

create rule audit_log_no_update as on update to public.audit_log do instead nothing;
create rule audit_log_no_delete as on delete to public.audit_log do instead nothing;

create table public.ledger_entries (
  id         bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  tx_id      uuid not null,
  account    text not null,
  entry_type text not null check (entry_type in ('debit', 'credit')),
  amount_etb numeric(14,2) not null check (amount_etb > 0),
  memo       text
);

create index ledger_tx_idx      on public.ledger_entries (tx_id);
create index ledger_account_idx on public.ledger_entries (account, created_at);

create rule ledger_no_update as on update to public.ledger_entries do instead nothing;
create rule ledger_no_delete as on delete to public.ledger_entries do instead nothing;

-- Nobody but the transaction itself may append to either table: all writes arrive
-- through SECURITY DEFINER functions owned by postgres. Client roles get SELECT only
-- where a policy allows it (audit: none; ledger: none in Phase 0).
grant select on public.ledger_entries to service_role;
grant select on public.audit_log to service_role;
