-- 00 · Structural gates: RLS everywhere, no client write path to trust tables,
-- SECURITY DEFINER functions pinned to a search_path.
begin;
create extension if not exists pgtap;
set search_path = public, extensions;
select plan(5);

select is(
  (select count(*) from pg_class c
     join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity
     and not exists (select 1 from pg_depend d where d.objid = c.oid and d.deptype = 'e')),
  0::bigint,
  'every application table in public has RLS enabled'
);

select is(
  (select count(*) from information_schema.role_table_grants
    where table_schema = 'public'
      and table_name in ('verifications', 'audit_log', 'ledger_entries')
      and grantee in ('anon', 'authenticated')
      and privilege_type in ('INSERT', 'UPDATE', 'DELETE')),
  0::bigint,
  'no client role holds write grants on trust tables'
);

select is(
  (select count(*) from pg_policies
    where schemaname = 'public' and tablename = 'verifications'
      and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL')),
  0::bigint,
  'verifications has zero client write policies (RPC-only writes)'
);

select is(
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef
     and not exists (select 1 from unnest(coalesce(p.proconfig, '{}'::text[])) cfg
                     where cfg like 'search_path=%')),
  0::bigint,
  'every SECURITY DEFINER function pins search_path'
);

select is(
  (select count(*) from pg_policies
    where schemaname = 'public' and tablename = 'listings'),
  5::bigint,
  'listings carries exactly 5 policies'
);

select * from finish();
rollback;
