-- VizoraMax Short: read-only, partial-install-safe verification
-- Run after any setup stage. Every statement is SELECT-only.
-- Missing tables/functions are reported as absent instead of aborting the script.

-- 1) Required tables: one row per expected table, including missing ones.
with expected(table_name) as (
  values
    ('profiles'),('producer_profiles'),('series'),('episodes'),('favorites'),
    ('watch_progress'),('license_agreements'),('vip_memberships'),('ad_events'),
    ('producer_ledger'),('audit_logs'),('brand_partners'),
    ('producer_revenue_batches'),('producer_revenue_items'),('producer_payouts'),
    ('content_review_events')
)
select
  e.table_name,
  (c.oid is not null) as exists_in_public,
  coalesce(c.relrowsecurity, false) as rls_enabled,
  coalesce(c.relforcerowsecurity, false) as rls_forced
from expected e
left join pg_namespace n on n.nspname = 'public'
left join pg_class c on c.relnamespace = n.oid
  and c.relname = e.table_name and c.relkind in ('r','p')
order by e.table_name;

-- 2) Existing policies for core, finance, partner, review and storage objects.
select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where (schemaname = 'public' and tablename in (
    'profiles','producer_profiles','series','episodes','favorites',
    'watch_progress','license_agreements','vip_memberships','ad_events',
    'producer_ledger','audit_logs','brand_partners','producer_revenue_batches',
    'producer_revenue_items','producer_payouts','content_review_events'
  ))
  or (schemaname = 'storage' and tablename = 'objects')
order by schemaname, tablename, policyname;

-- 3) Private media buckets. Each expected bucket should exist and public=false.
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
where id in ('vizoramax-private-videos','vizoramax-private-covers')
order by id;

-- 4) Required RPC/helper functions. Missing functions appear with exists=false.
with expected(function_name) as (
  values
    ('is_admin'),
    ('producer_create_series'),
    ('producer_update_series_draft'),
    ('producer_create_episode'),
    ('producer_update_episode_draft'),
    ('producer_submit_series_for_review'),
    ('producer_submit_episode_for_review'),
    ('producer_set_episode_video_asset'),
    ('producer_set_series_cover_asset'),
    ('log_content_status_change'),
    ('validate_producer_revenue_item_links'),
    ('validate_producer_payout_links_and_limit'),
    ('prevent_batch_financial_link_breakage'),
    ('guard_revenue_batch_after_approval'),
    ('guard_revenue_item_after_approval'),
    ('guard_paid_payout_immutability')
)
select
  e.function_name,
  (p.oid is not null) as exists_in_public,
  case when p.oid is not null
    then pg_get_function_identity_arguments(p.oid) end as arguments,
  case when p.oid is not null
    then has_function_privilege('authenticated', p.oid, 'EXECUTE') end
    as authenticated_can_execute,
  case when p.oid is not null
    then has_function_privilege('anon', p.oid, 'EXECUTE') end
    as anon_can_execute,
  case when e.function_name = 'is_admin' and p.oid is not null
    then pg_get_functiondef(p.oid) end as is_admin_definition
from expected e
left join pg_namespace n on n.nspname = 'public'
left join pg_proc p on p.pronamespace = n.oid and p.proname = e.function_name
order by e.function_name;

-- 5) Partner carousel table and policy state (safe when table is absent).
select
  c.relname as table_name,
  (c.oid is not null) as exists_in_public,
  coalesce(c.relrowsecurity, false) as rls_enabled,
  p.policyname,
  p.roles,
  p.cmd,
  p.qual,
  p.with_check
from (values ('brand_partners')) as expected(table_name)
left join pg_namespace n on n.nspname = 'public'
left join pg_class c on c.relnamespace = n.oid
  and c.relname = expected.table_name and c.relkind in ('r','p')
left join pg_policies p on p.schemaname = 'public'
  and p.tablename = expected.table_name
order by p.policyname;

-- 6) Content review constraints (safe when the table is absent).
select
  con.conname,
  pg_get_constraintdef(con.oid) as constraint_definition
from pg_constraint con
where con.conrelid = to_regclass('public.content_review_events')
  and con.contype = 'c'
order by con.conname;

-- Notes:
-- - A missing row/table is not automatically proof of a security defect; compare it
--   with the installation stage that has actually been applied.
-- - This script does not create, alter, insert, update or delete anything.
