-- VizoraMax Short: read-only post-install verification
-- Run only AFTER all setup SQL files have been applied.
-- Every statement is SELECT-only; this file does not modify data or schema.

-- 1) Required public tables and whether RLS is enabled.
select
  n.nspname as schema_name,
  c.relname as table_name,
  c.relrowsecurity as rls_enabled,
  c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relkind = 'r'
  and c.relname in (
    'profiles','producer_profiles','series','episodes','favorites',
    'watch_progress','license_agreements','vip_memberships','ad_events',
    'producer_ledger','audit_logs','brand_partners','producer_revenue_batches',
    'producer_revenue_items','producer_payouts','content_review_events'
  )
order by c.relname;

-- 2) Policies for core and finance tables.
select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where schemaname in ('public','storage')
  and tablename in (
    'profiles','producer_profiles','series','episodes','favorites',
    'watch_progress','license_agreements','vip_memberships','ad_events',
    'producer_ledger','audit_logs','brand_partners','producer_revenue_batches',
    'producer_revenue_items','producer_payouts','content_review_events','objects'
  )
order by schemaname, tablename, policyname;

-- 3) Private media buckets. Both rows must show public = false.
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
where id in ('vizoramax-private-videos','vizoramax-private-covers')
order by id;

-- 4) Required RPC and Edge Function helper database functions.
select
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'is_admin',
    'producer_create_series',
    'producer_update_series_draft',
    'producer_create_episode',
    'producer_update_episode_draft',
    'producer_submit_series_for_review',
    'producer_submit_episode_for_review',
    'producer_set_episode_video_asset',
    'producer_set_series_cover_asset',
    'log_content_status_change',
    'validate_producer_revenue_item_links',
    'validate_producer_payout_links_and_limit',
    'prevent_batch_financial_link_breakage',
    'guard_revenue_batch_after_approval',
    'guard_revenue_item_after_approval',
    'guard_paid_payout_immutability'
  )
order by p.proname;

-- 5) Verify admin MFA gate definition.
select pg_get_functiondef('public.is_admin()'::regprocedure) as is_admin_definition;

-- 6) Partner carousel must have RLS and the expected public-read/admin-manage policies.
select
  c.relname as table_name,
  c.relrowsecurity as rls_enabled,
  p.policyname,
  p.roles,
  p.cmd,
  p.qual,
  p.with_check
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
left join pg_policies p on p.schemaname = 'public' and p.tablename = c.relname
where n.nspname = 'public'
  and c.relname = 'brand_partners'
order by p.policyname;

-- 7) Confirm public rows are limited to active, permission-confirmed partners.
select count(*) as publicly_eligible_partner_count
from public.brand_partners
where is_active = true and permission_confirmed = true;

-- 6) Review event entity constraint and recent event totals.
select conname, pg_get_constraintdef(oid) as constraint_definition
from pg_constraint
where conrelid = 'public.content_review_events'::regclass
  and contype = 'c';

select entity_type, event_type, count(*) as event_count
from public.content_review_events
group by entity_type, event_type
order by entity_type, event_type;
