-- VizoraMax Short: series-level revenue details and payout tracking
-- Adds auditable source lines beneath each producer's monthly revenue batch.
-- No payment is initiated by this schema.

begin;

create table if not exists public.producer_revenue_items (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.producer_revenue_batches(id) on delete restrict,
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  series_id uuid references public.series(id) on delete restrict,
  source_type text not null
    check (source_type in ('advertising', 'vip_pool', 'sponsorship', 'licensing', 'other')),
  source_reference text,
  gross_amount numeric(14,2) not null default 0 check (gross_amount >= 0),
  refunds_and_chargebacks numeric(14,2) not null default 0 check (refunds_and_chargebacks >= 0),
  verified_direct_fees numeric(14,2) not null default 0 check (verified_direct_fees >= 0),
  applicable_indirect_taxes numeric(14,2) not null default 0 check (applicable_indirect_taxes >= 0),
  eligible_revenue_amount numeric(14,2) not null default 0 check (eligible_revenue_amount >= 0),
  producer_share_percent numeric(5,2) not null
    check (producer_share_percent between 0 and 100),
  platform_share_percent numeric(5,2) not null
    check (platform_share_percent between 0 and 100),
  producer_amount numeric(14,2) not null default 0 check (producer_amount >= 0),
  platform_amount numeric(14,2) not null default 0 check (platform_amount >= 0),
  currency char(3) not null,
  source_period_start date not null,
  source_period_end date not null,
  calculation_details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  check (source_period_end >= source_period_start),
  check (round(producer_share_percent + platform_share_percent, 2) = 100),
  check (round(producer_amount + platform_amount, 2) = round(eligible_revenue_amount, 2)),
  check (
    round(gross_amount - refunds_and_chargebacks - verified_direct_fees - applicable_indirect_taxes, 2)
      = round(eligible_revenue_amount, 2)
  )
);

create index if not exists idx_revenue_items_batch
  on public.producer_revenue_items(batch_id);
create index if not exists idx_revenue_items_producer_series_period
  on public.producer_revenue_items(producer_id, series_id, source_period_start desc);
create index if not exists idx_revenue_items_source
  on public.producer_revenue_items(source_type, source_reference);

alter table public.producer_revenue_items enable row level security;

create policy producer_revenue_items_read_owner_admin
  on public.producer_revenue_items
  for select to authenticated
  using (
    public.is_admin()
    or public.owns_producer_profile(producer_id)
  );

-- Payout records are separate from calculated earnings. A batch can be approved
-- without being paid; a payout requires a verified external payment reference.
create table if not exists public.producer_payouts (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  batch_id uuid not null references public.producer_revenue_batches(id) on delete restrict,
  amount numeric(14,2) not null check (amount > 0),
  currency char(3) not null,
  payout_status text not null default 'pending'
    check (payout_status in ('pending', 'approved', 'processing', 'paid', 'failed', 'cancelled')),
  payment_provider text,
  external_payment_reference text,
  failure_reason text,
  approved_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  check (
    payout_status <> 'paid'
    or (paid_at is not null and external_payment_reference is not null)
  )
);

create index if not exists idx_producer_payouts_producer_status
  on public.producer_payouts(producer_id, payout_status, created_at desc);

alter table public.producer_payouts enable row level security;

create policy producer_payouts_read_owner_admin
  on public.producer_payouts
  for select to authenticated
  using (
    public.is_admin()
    or public.owns_producer_profile(producer_id)
  );

-- No client-side mutation policies: trusted server actions must verify batch
-- ownership, amount, approval, payment-provider evidence and write audit logs.

commit;
