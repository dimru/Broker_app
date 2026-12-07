-- I-V1 (front half): a badge names a person. A staff user with no name on file
-- cannot issue, and the refusal says so — rather than surfacing later as
-- passed_requires_evidence, which reads as "your checklist is wrong".
begin;
select plan(3);

-- staff with a name
insert into auth.users (id, phone, phone_confirmed_at)
values ('e0000000-0000-4000-8000-000000000001', '+2519110000e1', now());
update public.users set name = 'Hanna Tesfaye', roles = array['verifier']
 where id = 'e0000000-0000-4000-8000-000000000001';

-- staff with no name
insert into auth.users (id, phone, phone_confirmed_at)
values ('e0000000-0000-4000-8000-000000000002', '+2519110000e2', now());
update public.users set name = null, roles = array['verifier']
 where id = 'e0000000-0000-4000-8000-000000000002';

insert into public.listings (id, vertical, tier, status, owner_id, title, price_etb, sub_city, lease_years_remaining)
values
  ('e0000000-0000-4000-8000-0000000000c1','rental','A','draft','e0000000-0000-4000-8000-000000000001','Named verifier',6000,'Kirkos',5),
  ('e0000000-0000-4000-8000-0000000000c2','rental','A','draft','e0000000-0000-4000-8000-000000000001','Nameless verifier',6000,'Kirkos',5);

-- 1. table-level: the users table does allow a null name, which is why the RPC guard exists
select is(
  (select is_nullable from information_schema.columns
    where table_schema='public' and table_name='users' and column_name='name'),
  'YES',
  'users.name is nullable — so issuance, not the column, must guard attribution'
);

-- 2. a nameless staff user is refused with a message about the name
select set_config('request.jwt.claim.sub','e0000000-0000-4000-8000-000000000002', true);
set local role authenticated;
select throws_ok(
  $$select public.issue_verification('listing','e0000000-0000-4000-8000-0000000000c2',
      'condition_report','e0000000-0000-4000-8000-000000000002',
      '[{"item":"x","result":"pass"}]'::jsonb,'[]'::jsonb,90,null,500)$$,
  '22023',
  null,
  'a verifier with no name cannot issue, and the refusal names the reason'
);

-- 3. same everything, verifier named → succeeds
reset role;
select set_config('request.jwt.claim.sub','e0000000-0000-4000-8000-000000000001', true);
set local role authenticated;
select lives_ok(
  $$select public.issue_verification('listing','e0000000-0000-4000-8000-0000000000c1',
      'condition_report','e0000000-0000-4000-8000-000000000001',
      '[{"item":"x","result":"pass"}]'::jsonb,'[]'::jsonb,90,null,500)$$,
  'the same call succeeds once the verifier is named'
);
reset role;

select * from finish();
rollback;
