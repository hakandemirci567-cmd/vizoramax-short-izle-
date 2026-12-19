-- VizoraMax Short: auditable monthly producer revenue statements.
-- Apply after migration 009. This creates storage and RLS only; it does not calculate or pay revenue.

create table if not exists public.producer_revenue_statements (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  period_start date not null,
  period_end date not null,
  currency char(3) not null default 'TRY',
  statement_status text not null default 'draft'
    check (statement_status in ('draft', 'review', 'approved', 'paid', 'reversed')),
  calculation_basis text,
  closed_at timestamptz,
  approved_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  check (period_end >= period_start),
  unique (producer_id, period_start, period_end, currency),
  unique (id, producer_id)
);

create table if not exists public.producer_revenue_statement_lines (
  id uuid primary key default gen_random_uuid(),
  statement_id uuid not null,
  producer_id uuid not null,
  series_id uuid references public.series(id) on delete restrict,
  revenue_source text not null
    check (revenue_source in ('advertising', 'vip_pool', 'adjustment')),
  gross_revenue numeric(14,2) not null default 0 check (gross_revenue >= 0),
  deductions numeric(14,2) not null default 0 check (deductions >= 0),
  distributable_revenue numeric(14,2) not null,
  producer_share_percent numeric(5,2) not null
    check (producer_share_percent between 0 and 100),
  producer_amount numeric(14,2) not null,
  platform_share_percent numeric(5,2)
    generated always as (100.00 - producer_share_percent) stored,
  platform_amount numeric(14,2) not null,
  currency char(3) not null default 'TRY',
  source_reference text,
  calculation_note text,
  created_at timestamptz not null default now(),
  constraint producer_statement_line_statement_owner_fk
    foreign key (statement_id, producer_id)
    references public.producer_revenue_statements(id, producer_id)
    on delete cascade,
  constraint producer_statement_line_net_check
    check (distributable_revenue = gross_revenue - deductions),
  constraint producer_statement_line_split_check
    check (round(producer_amount + platform_amount, 2) = round(distributable_revenue, 2)),
  constraint producer_statement_line_producer_amount_check
    check (round(producer_amount, 2) = round(distributable_revenue * producer_share_percent / 100.00, 2)),
  constraint producer_statement_line_platform_amount_check
    check (round(platform_amount, 2) = round(distributable_revenue * (100.00 - producer_share_percent) / 100.00, 2))
);

create index if not exists idx_producer_statements_owner_period
  on public.producer_revenue_statements(producer_id, period_start desc);
create index if not exists idx_producer_statement_lines_statement
  on public.producer_revenue_statement_lines(statement_id, series_id);

alter table public.producer_revenue_statements enable row level security;
alter table public.producer_revenue_statement_lines enable row level security;

create policy producer_statements_read_owner_admin
  on public.producer_revenue_statements
  for select to authenticated
  using (public.is_admin() or public.owns_producer_profile(producer_id));

create policy producer_statement_lines_read_owner_admin
  on public.producer_revenue_statement_lines
  for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1
      from public.producer_revenue_statements st
      where st.id = producer_revenue_statement_lines.statement_id
        and st.producer_id = producer_revenue_statement_lines.producer_id
        and public.owns_producer_profile(st.producer_id)
    )
  );


-- Keep each statement line tied to the same producer and reporting currency as
-- its parent statement; reject a series owned by a different studio.
create or replace function public.validate_producer_statement_line()
returns trigger
language plpgsql
security definer
set search_path = ''
as $
declare
  statement_currency char(3);
  series_producer_id uuid;
begin
  select st.currency into statement_currency
  from public.producer_revenue_statements st
  where st.id = new.statement_id and st.producer_id = new.producer_id;

  if statement_currency is null then
    raise exception 'Revenue statement not found for producer';
  end if;

  if new.currency <> statement_currency then
    raise exception 'Statement line currency must match its statement';
  end if;

  if new.series_id is not null then
    select s.producer_id into series_producer_id
    from public.series s where s.id = new.series_id;
    if series_producer_id is distinct from new.producer_id then
      raise exception 'Statement line series must belong to the same producer';
    end if;
  end if;
  return new;
end;
$;

create trigger producer_statement_line_validate
  before insert or update on public.producer_revenue_statement_lines
  for each row execute function public.validate_producer_statement_line();

-- No client INSERT/UPDATE/DELETE policies: only trusted server-side processes
-- using the service role may create, review, approve, reverse, or settle statements.
-- Amounts must be derived from verified provider reports and the signed contract;
-- this schema does not decide tax, VAT, app-store, refund, or payment-fee treatment.
