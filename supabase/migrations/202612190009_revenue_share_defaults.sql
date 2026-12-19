-- VizoraMax Short: standard producer/platform revenue share defaults.
-- Apply after the base schema and migrations 001-008.
-- This stores contract percentages only; it does not calculate revenue or payouts.

alter table public.license_agreements
  alter column revenue_share_percent set default 40.00;

alter table public.license_agreements
  alter column revenue_share_percent set not null;

alter table public.license_agreements
  add column if not exists platform_share_percent numeric(5,2)
  generated always as (100.00 - revenue_share_percent) stored;

comment on column public.license_agreements.revenue_share_percent is
  'Producer share under the signed agreement; new agreements default to 40 percent. Contract-specific exceptions are allowed.';
comment on column public.license_agreements.platform_share_percent is
  'Generated remainder of the signed agreement share (100 minus producer share); standard new agreement default is 60 percent.';
