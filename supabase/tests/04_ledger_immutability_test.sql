-- 04 · Append-only guarantees for ledger and audit (§6)
begin;
create extension if not exists pgtap;
set search_path = public, extensions;
create schema if not exists tests;
create function tests.throws_code(p_sql text, p_code char(5)) returns boolean
language plpgsql as $$
declare st text;
begin execute p_sql; return false;
exception when others then
  get stacked diagnostics st = returned_sqlstate; return st = p_code;
end $$;
grant usage on schema tests to public;
grant execute on function tests.throws_code(text, char(5)) to public;
select plan(7);

create function public.test_assert_ledger_balanced() returns trigger
language plpgsql security definer set search_path = '' as $$
declare d numeric; c numeric;
begin
  select coalesce(sum(amount_etb),0) into d from public.ledger_entries where tx_id = new.tx_id and entry_type = 'debit';
  select coalesce(sum(amount_etb),0) into c from public.ledger_entries where tx_id = new.tx_id and entry_type = 'credit';
  if d <> c then raise exception 'ledger transaction % unbalanced: % <> %', new.tx_id, d, c; end if;
  return new;
end $$;
create trigger test_ledger_balanced after insert on public.ledger_entries
  for each row execute function public.test_assert_ledger_balanced();

select lives_ok(
  $$insert into public.ledger_entries (tx_id, account, entry_type, amount_etb, memo) values
      ('cccccccc-0000-4000-8000-000000000001', 'verification_fee_cash', 'debit', 500, 'SAMPLE'),
      ('cccccccc-0000-4000-8000-000000000001', 'revenue_verification', 'credit', 500, 'SAMPLE')$$,
  'a balanced transaction posts');
select ok(tests.throws_code(
  $$insert into public.ledger_entries (tx_id, account, entry_type, amount_etb) values
      ('cccccccc-0000-4000-8000-000000000002', 'escrow_held', 'debit', 75000)$$, 'P0001'),
  'an unbalanced posting is refused');
update public.ledger_entries set amount_etb = 1 where account = 'verification_fee_cash';
select is((select sum(amount_etb) from public.ledger_entries where account = 'verification_fee_cash'),
  500.00::numeric, 'ledger rows are immutable');
delete from public.ledger_entries;
select is((select count(*) from public.ledger_entries), 2::bigint, 'ledger rows cannot be deleted');
insert into public.audit_log (action, entity_type) values ('test_action', 'test');
update public.audit_log set action = 'tampered';
select is((select count(*) from public.audit_log where action = 'test_action'), 1::bigint, 'audit rows are immutable');
delete from public.audit_log;
select is((select count(*) from public.audit_log where action = 'test_action'), 1::bigint, 'audit rows cannot be deleted');
set local role anon;
select ok(tests.throws_code(
  $$insert into public.ledger_entries (tx_id, account, entry_type, amount_etb) values
      (gen_random_uuid(), 'x', 'debit', 1)$$, '42501'),
  'anon cannot post to the ledger');
reset role;

select * from finish();
rollback;
