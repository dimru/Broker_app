-- 0003 · reference data structure (rows are seeded separately, see supabase/seed.sql)

create table public.sub_cities (
  id      smallint primary key generated always as identity (start with 1),
  name_am text not null unique,
  name_en text not null unique
);

grant select on public.sub_cities, public.ops_verifiers to anon, authenticated, service_role;
