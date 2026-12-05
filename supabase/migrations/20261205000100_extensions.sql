-- 0001 · extensions (§6 of the build brief)
-- Supabase provides pgmq and pg_cron on the platform. Locally we install whatever
-- the host offers and RAISE NOTICE instead of failing the build, so the same
-- migration set applies verbatim in both environments.
create extension if not exists pgcrypto;
create extension if not exists pg_trgm;
create extension if not exists postgis;

do $$
declare
  cron_db text := coalesce(current_setting('cron.database_name', true), '');
begin
  if not exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    raise notice 'pg_cron unavailable on this host — scheduling deferred to migration 0009';
  elsif cron_db <> '' and current_database() <> cron_db then
    -- pg_cron runs from one database only; on Supabase that database is `postgres`,
    -- where the extension (and later, our schedules) live.
    raise notice 'pg_cron exists but this database (%) is not cron.database_name (%)', current_database(), cron_db;
  else
    -- "Available" does not imply creatable: without shared_preload_libraries the
    -- extension's SQL script fails on the cron.* GUCs. The contract of this
    -- migration is "apply verbatim everywhere, NOTICE what is missing", so a
    -- host that cannot create it must not abort the build.
    begin
      execute 'create extension if not exists pg_cron';
    exception when others then
      raise notice 'pg_cron could not be created here (%): scheduling deferred to migration 0009', sqlerrm;
    end;
  end if;

  if exists (select 1 from pg_available_extensions where name = 'pgmq') then
    execute 'create extension if not exists pgmq';
  else
    raise notice 'pgmq unavailable on this host — ops queue arrives with Supabase platform (Gate 4)';
  end if;
end $$;
