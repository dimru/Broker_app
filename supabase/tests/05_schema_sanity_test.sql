-- 05 · Schema sanity against doc 04 §5 and the brief's additions
begin;
create extension if not exists pgtap;
set search_path = public, extensions;
select plan(9);

select col_type_is('public', 'listings', 'lease_years_remaining', 'smallint',
  'lease_years_remaining is a typed integer column, not a sentence (§2.2)');
select has_column('public', 'listings', 'verification_ref', 'listings carry badge fields (doc 04 §5.1)');
select col_type_is('public', 'verifications', 'assigned_to_name_snapshot', 'text',
  'verification rows snapshot the verifier name');
select is(
  (select count(*) from pg_trigger where tgname = 'trg_live_verification' and not tgisinternal),
  1::bigint, 'the Tier A liveness trigger exists');
select is(
  (select count(*) from pg_indexes where indexname = 'one_passed_verification_per_subject'),
  1::bigint, 'the one-live-verification-per-subject index exists');
select is(
  (select count(*) from pg_rules
    where tablename in ('audit_log','ledger_entries')
      and rulename in ('audit_log_no_update','audit_log_no_delete','ledger_no_update','ledger_no_delete')),
  4::bigint, 'four DO INSTEAD NOTHING rules guard append-only tables');
select is(
  (select count(*) from pg_proc
    where proname in ('issue_verification','expire_verification','publish_listing','write_audit') and prosecdef),
  4::bigint, 'the four Phase 0 trust functions are SECURITY DEFINER');
select is(
  (select count(*) from pg_proc where proname in ('release_escrow_tranche','compute_trust_score')),
  0::bigint, 'escrow release and trust scoring are NOT implemented early (Phase 2 / Gate 7)');
select enum_has_labels('public', 'vertical', array['rental','sale','vehicle','goods'],
  'vertical enum matches doc 04 §5.1 exactly');

select * from finish();
rollback;
