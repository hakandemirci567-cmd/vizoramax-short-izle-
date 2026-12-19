-- VizoraMax Short: producer revenue-share accounting foundation
-- This migration records auditable monthly revenue calculations.
-- It does NOT initiate payments or calculate tax liabilities.

begin;

-- The standard agreement allocates 40% to the producer; the platform retains 60%.
-- Special agreements must explicitly store their negotiated producer percentage.
alter table public.license_agreements
  alter column revenue_share_percent set default 40;

create table if not exists public.producer_revenue_batches (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  period_start date not null,
  period_end date not null,
  currency char(3) not null,
  status text not null default 'draft'
    check (status in ('draft', 'reconciled', 'approved', 'paid', 'void')),
  source_gross_amount numeric(14,2) not null default 0
    check (source_gross_amount >= 0),
  refunds_and_chargebacks numeric(14,2) not null default 0
    check (refunds_and_chargebacks >= 0),
  verified_direct_fees numeric(14,2) not null default 0
    check (verified_direct_fees >= 0),
  applicable_indirect_taxes numeric(14,2) not null default 0
    check (applicable_indirect_taxes >= 0),
  eligible_revenue_amount numeric(14,2) not null default 0
    check (eligible_revenue_amount >= 0),
  platform_share_percent numeric(5,2) not null default 60
    check (platform_share_percent between 0 and 100),
  producer_share_percent numeric(5,2) not null default 40
    check (producer_share_percent between 0 and 100),
  platform_amount numeric(14,2) not null default 0
    check (platform_amount >= 0),
  producer_amount numeric(14,2) not null default 0
    check (producer_amount >= 0),
  calculation_version text not null default 'standard-60-40-v1',
  reconciliation_notes text,
  created_at timestamptz not null default now(),
  reconciled_at timestamptz,
  approved_at timestamptz,
  paid_at timestamptz,
  check (period_end >= period_start),
  check (round(platform_share_percent + producer_share_percent, 2) = 100),
  check (
    round(platform_amount + producer_amount, 2)
      = round(eligible_revenue_amount, 2)
  ),
  check (
    round(
      source_gross_amount
      - refunds_and_chargebacks
      - verified_direct_fees
      - applicable_indirect_taxes,
      2
    ) = round(eligible_revenue_amount, 2)
  ),
  unique (producer_id, period_start, period_end, currency)
);

-- Each ledger row is an auditable source allocation within a monthly batch.
-- Existing amount remains the amount payable/accrued to the producer.
alter table public.producer_ledger
  add column if not exists eligible_revenue_amount numeric(14,2)
    check (eligible_revenue_amount is null or eligible_revenue_amount >= 0),
  add column if not exists producer_share_percent numeric(5,2)
    check (producer_share_percent is null or producer_share_percent between 0 and 100),
  add column if not exists platform_share_percent numeric(5,2)
    check (platform_share_percent is null or platform_share_percent between 0 and 100),
  add column if not exists platform_amount numeric(14,2)
    check (platform_amount is null or platform_amount >= 0),
  add column if not exists calculation_batch_id uuid
    references public.producer_revenue_batches(id) on delete restrict,
  add column if not exists calculation_details jsonb not null default '{}'::jsonb;

create index if not exists idx_revenue_batches_producer_period
  on public.producer_revenue_batches(producer_id, period_start desc);

create index if not exists idx_ledger_batch
  on public.producer_ledger(calculation_batch_id);

alter table public.producer_revenue_batches enable row level security;

create policy producer_revenue_batches_read_owner_admin
  on public.producer_revenue_batches
  for select to authenticated
  using (
    public.is_admin()
    or public.owns_producer_profile(producer_id)
  );

-- No client insert/update/delete policy is created.
-- Batch creation, reconciliation, approval and payment marking must be
-- performed by a trusted server process with audit logging.

commit;
