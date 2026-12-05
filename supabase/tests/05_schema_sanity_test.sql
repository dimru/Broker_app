-- 05 · Schema sanity: the shapes this product is required to have (§2.2, §2.3)
begin;
create extension if not exists pgtap;
set search_path = public, extensions;
select plan(8);

select col_type_is('public', 'listings', 'lease_years_remaining', 'smallint',
  'lease_years_remaining is a typed integer column, not a sentence (§2.2)');

select col_type_is('public', 'verifications', 'verifier_name_snapshot', 'text',
  'verification rows snapshot the verifier name (Evidence Sheet survives staff turnover)');

select has_column('public', 'listings', 'verification_ref',
  'listings point at the verification backing their badge');

select is(
  (select count(*) from pg_trigger
    where tgname = 'trg_tier_a_requires_verification' and not tgisinternal),
  1::bigint,
  'the Tier A liveness trigger exists'
);

select is(
  (select count(*) from pg_indexes where indexname = 'one_passed_verification_per_listing'),
  1::bigint,
  'the one-live-verification storage index exists'
);

select is(
  (select count(*) from pg_rules
    where tablename in ('audit_log', 'ledger_entries')
      and rulename in ('audit_log_no_update','audit_log_no_delete','ledger_no_update','ledger_no_delete')),
  4::bigint,
  'four DO INSTEAD NOTHING rules guard the append-only tables (§6)'
);

select is(
  (select count(*) from pg_proc
    where proname in ('issue_verification', 'expire_verification', 'publish_listing')
      and prosecdef),
  3::bigint,
  'the three Phase 0 trust RPCs are SECURITY DEFINER'
);

select is(
  (select count(*) from pg_proc
    where proname in ('release_escrow_tranche', 'compute_trust_score')),
  0::bigint,
  'escrow release and trust scoring are NOT implemented early (Phase 2 / Gate 7 by design)'
);

select * from finish();
rollback;
