-- VizoraMax Short: isolated, contract-specific producer revenue ledger.
-- Applied to the live Supabase project after validating the existing schema.
-- Revenue lines snapshot the active agreement split; no client-side financial writes.
begin;

create table if not exists public.producer_revenue_batches (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  period_start date not null,
  period_end date not null,
  currency char(3) not null default 'TRY',
  status text not null default 'draft' check (status in ('draft','reconciled','approved','paid','void')),
  source_gross_amount numeric(14,2) not null default 0 check (source_gross_amount >= 0),
  refunds_and_chargebacks numeric(14,2) not null default 0 check (refunds_and_chargebacks >= 0),
  verified_direct_fees numeric(14,2) not null default 0 check (verified_direct_fees >= 0),
  applicable_indirect_taxes numeric(14,2) not null default 0 check (applicable_indirect_taxes >= 0),
  eligible_revenue_amount numeric(14,2) not null default 0 check (eligible_revenue_amount >= 0),
  platform_amount numeric(14,2) not null default 0 check (platform_amount >= 0),
  producer_amount numeric(14,2) not null default 0 check (producer_amount >= 0),
  calculation_version text not null default 'contract-snapshot-v1',
  reconciliation_notes text,
  created_at timestamptz not null default now(),
  reconciled_at timestamptz,
  approved_at timestamptz,
  paid_at timestamptz,
  check (period_end >= period_start),
  check (round(source_gross_amount-refunds_and_chargebacks-verified_direct_fees-applicable_indirect_taxes,2)=round(eligible_revenue_amount,2)),
  check (round(platform_amount+producer_amount,2)=round(eligible_revenue_amount,2)),
  unique (producer_id,period_start,period_end,currency)
);

create table if not exists public.producer_revenue_items (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.producer_revenue_batches(id) on delete restrict,
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  agreement_id uuid not null references public.license_agreements(id) on delete restrict,
  series_id uuid not null references public.series(id) on delete restrict,
  source_type text not null check (source_type in ('advertising','vip_pool','sponsorship','licensing','other')),
  source_reference text,
  gross_amount numeric(14,2) not null check (gross_amount >= 0),
  refunds_and_chargebacks numeric(14,2) not null default 0 check (refunds_and_chargebacks >= 0),
  verified_direct_fees numeric(14,2) not null default 0 check (verified_direct_fees >= 0),
  applicable_indirect_taxes numeric(14,2) not null default 0 check (applicable_indirect_taxes >= 0),
  eligible_revenue_amount numeric(14,2) not null check (eligible_revenue_amount >= 0),
  producer_share_percent numeric(5,2) not null check (producer_share_percent between 0 and 100),
  platform_share_percent numeric(5,2) not null check (platform_share_percent between 0 and 100),
  producer_amount numeric(14,2) not null check (producer_amount >= 0),
  platform_amount numeric(14,2) not null check (platform_amount >= 0),
  currency char(3) not null,
  source_period_start date not null,
  source_period_end date not null,
  calculation_details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  check (source_period_end >= source_period_start),
  check (round(producer_share_percent+platform_share_percent,2)=100),
  check (round(producer_amount+platform_amount,2)=round(eligible_revenue_amount,2)),
  check (round(gross_amount-refunds_and_chargebacks-verified_direct_fees-applicable_indirect_taxes,2)=round(eligible_revenue_amount,2)),
  unique (source_type,source_reference)
);
create index if not exists idx_revenue_batches_producer_period on public.producer_revenue_batches(producer_id,period_start desc);
create index if not exists idx_revenue_items_producer_series_period on public.producer_revenue_items(producer_id,series_id,source_period_start desc);
create index if not exists idx_revenue_items_batch on public.producer_revenue_items(batch_id);

create table if not exists public.producer_payouts (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  batch_id uuid not null references public.producer_revenue_batches(id) on delete restrict,
  amount numeric(14,2) not null check (amount > 0),
  currency char(3) not null,
  payout_status text not null default 'pending' check (payout_status in ('pending','approved','processing','paid','failed','cancelled')),
  payment_provider text,
  external_payment_reference text,
  failure_reason text,
  approved_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  check (payout_status <> 'paid' or (paid_at is not null and external_payment_reference is not null))
);
create index if not exists idx_producer_payouts_owner_status on public.producer_payouts(producer_id,payout_status,created_at desc);

alter table public.producer_revenue_batches enable row level security;
alter table public.producer_revenue_items enable row level security;
alter table public.producer_payouts enable row level security;

drop policy if exists producer_revenue_batches_read_owner_admin on public.producer_revenue_batches;
create policy producer_revenue_batches_read_owner_admin on public.producer_revenue_batches
for select to authenticated using (
  (app_private.is_admin() and (select auth.jwt()->>'aal')='aal2')
  or exists(select 1 from public.producer_profiles p where p.id=producer_revenue_batches.producer_id and p.user_id=(select auth.uid()))
);
drop policy if exists producer_revenue_items_read_owner_admin on public.producer_revenue_items;
create policy producer_revenue_items_read_owner_admin on public.producer_revenue_items
for select to authenticated using (
  (app_private.is_admin() and (select auth.jwt()->>'aal')='aal2')
  or exists(select 1 from public.producer_profiles p where p.id=producer_revenue_items.producer_id and p.user_id=(select auth.uid()))
);
drop policy if exists producer_payouts_read_owner_admin on public.producer_payouts;
create policy producer_payouts_read_owner_admin on public.producer_payouts
for select to authenticated using (
  (app_private.is_admin() and (select auth.jwt()->>'aal')='aal2')
  or exists(select 1 from public.producer_profiles p where p.id=producer_payouts.producer_id and p.user_id=(select auth.uid()))
);
revoke all on public.producer_revenue_batches,public.producer_revenue_items,public.producer_payouts from anon,authenticated;
grant select on public.producer_revenue_batches,public.producer_revenue_items,public.producer_payouts to authenticated;

create or replace function app_private.validate_revenue_item_links()
returns trigger language plpgsql security definer set search_path=''
as $$
declare
  bp uuid; bc char(3); ap uuid; asid uuid; ast text; ad1 date; ad2 date; rp numeric(5,2); pp numeric(5,2); sp uuid;
begin
  select producer_id,currency into bp,bc from public.producer_revenue_batches where id=new.batch_id for key share;
  if bp is null or new.producer_id is distinct from bp or new.currency is distinct from bc then raise exception 'Revenue item producer/currency must match its batch'; end if;
  select producer_id,series_id,agreement_status,start_date,end_date,revenue_share_percent,platform_share_percent
    into ap,asid,ast,ad1,ad2,rp,pp from public.license_agreements where id=new.agreement_id for key share;
  if ap is null or ap is distinct from new.producer_id or (asid is not null and asid is distinct from new.series_id)
     or ast not in ('active','expired') or (ad1 is not null and new.source_period_start<ad1)
     or (ad2 is not null and new.source_period_end>ad2) or rp is distinct from new.producer_share_percent
     or pp is distinct from new.platform_share_percent then
    raise exception 'Revenue item must match its producer, series, period and signed agreement split';
  end if;
  select producer_id into sp from public.series where id=new.series_id for key share;
  if sp is distinct from new.producer_id then raise exception 'Revenue item series must belong to the same producer'; end if;
  return new;
end; $$;
drop trigger if exists validate_revenue_item_links on public.producer_revenue_items;
create trigger validate_revenue_item_links before insert or update of batch_id,producer_id,agreement_id,series_id,currency,producer_share_percent,platform_share_percent,source_period_start,source_period_end
on public.producer_revenue_items for each row execute function app_private.validate_revenue_item_links();

create or replace function app_private.refresh_revenue_batch_totals()
returns trigger language plpgsql security definer set search_path=''
as $$
declare bid uuid;
begin
  bid:=coalesce(new.batch_id,old.batch_id);
  update public.producer_revenue_batches b set
    source_gross_amount=x.gross, refunds_and_chargebacks=x.refunds, verified_direct_fees=x.fees,
    applicable_indirect_taxes=x.taxes, eligible_revenue_amount=x.eligible,
    producer_amount=x.producer, platform_amount=x.platform
  from (select coalesce(sum(gross_amount),0)::numeric(14,2) gross,
    coalesce(sum(refunds_and_chargebacks),0)::numeric(14,2) refunds,
    coalesce(sum(verified_direct_fees),0)::numeric(14,2) fees,
    coalesce(sum(applicable_indirect_taxes),0)::numeric(14,2) taxes,
    coalesce(sum(eligible_revenue_amount),0)::numeric(14,2) eligible,
    coalesce(sum(producer_amount),0)::numeric(14,2) producer,
    coalesce(sum(platform_amount),0)::numeric(14,2) platform
    from public.producer_revenue_items where batch_id=bid) x
  where b.id=bid and b.status in ('draft','reconciled');
  if tg_op='DELETE' then return old; else return new; end if;
end; $$;
drop trigger if exists refresh_revenue_batch_totals on public.producer_revenue_items;
create trigger refresh_revenue_batch_totals after insert or update or delete on public.producer_revenue_items
for each row execute function app_private.refresh_revenue_batch_totals();

create or replace function app_private.validate_producer_payout()
returns trigger language plpgsql security definer set search_path=''
as $$
declare bp uuid; bc char(3); earned numeric(14,2); st text; reserved numeric(14,2);
begin
  select producer_id,currency,producer_amount,status into bp,bc,earned,st from public.producer_revenue_batches where id=new.batch_id for update;
  if bp is null or new.producer_id is distinct from bp or new.currency is distinct from bc then raise exception 'Payout producer/currency must match its batch'; end if;
  if st not in ('approved','paid') then raise exception 'Payout requires an approved batch'; end if;
  select coalesce(sum(amount),0) into reserved from public.producer_payouts where batch_id=new.batch_id and id is distinct from new.id and payout_status not in ('failed','cancelled');
  if reserved+new.amount>earned then raise exception 'Reserved payouts cannot exceed approved producer earnings'; end if;
  return new;
end; $$;
drop trigger if exists validate_producer_payout on public.producer_payouts;
create trigger validate_producer_payout before insert or update of batch_id,producer_id,amount,currency,payout_status
on public.producer_payouts for each row execute function app_private.validate_producer_payout();

create or replace function app_private.guard_revenue_batch_lock()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if old.status in ('approved','paid','void') and row(new.producer_id,new.period_start,new.period_end,new.currency,new.source_gross_amount,new.refunds_and_chargebacks,new.verified_direct_fees,new.applicable_indirect_taxes,new.eligible_revenue_amount,new.platform_amount,new.producer_amount,new.calculation_version)
    is distinct from row(old.producer_id,old.period_start,old.period_end,old.currency,old.source_gross_amount,old.refunds_and_chargebacks,old.verified_direct_fees,old.applicable_indirect_taxes,old.eligible_revenue_amount,old.platform_amount,old.producer_amount,old.calculation_version)
    then raise exception 'Approved revenue batch financial details are immutable'; end if;
  if old.status='paid' and new.status<>'paid' then raise exception 'Paid batch status is final'; end if;
  return new;
end; $$;
drop trigger if exists guard_revenue_batch_lock on public.producer_revenue_batches;
create trigger guard_revenue_batch_lock before update on public.producer_revenue_batches for each row execute function app_private.guard_revenue_batch_lock();

create or replace function app_private.guard_revenue_item_lock()
returns trigger language plpgsql security definer set search_path=''
as $$
declare st text; bid uuid;
begin
  if tg_op='UPDATE' and old.batch_id is distinct from new.batch_id then raise exception 'Revenue item cannot be moved between batches'; end if;
  bid:=case when tg_op='DELETE' then old.batch_id else new.batch_id end;
  select status into st from public.producer_revenue_batches where id=bid for update;
  if st in ('approved','paid','void') then raise exception 'Items in approved batches are immutable'; end if;
  if tg_op='DELETE' then return old; else return new; end if;
end; $$;
drop trigger if exists guard_revenue_item_lock on public.producer_revenue_items;
create trigger guard_revenue_item_lock before insert or update or delete on public.producer_revenue_items for each row execute function app_private.guard_revenue_item_lock();

create or replace function app_private.guard_paid_payout_lock()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  if old.payout_status='paid' and (new.payout_status<>'paid' or row(new.producer_id,new.batch_id,new.amount,new.currency,new.payment_provider,new.external_payment_reference,new.paid_at)
    is distinct from row(old.producer_id,old.batch_id,old.amount,old.currency,old.payment_provider,old.external_payment_reference,old.paid_at))
    then raise exception 'Paid payout record is immutable'; end if;
  return new;
end; $$;
drop trigger if exists guard_paid_payout_lock on public.producer_payouts;
create trigger guard_paid_payout_lock before update on public.producer_payouts for each row execute function app_private.guard_paid_payout_lock();

revoke all on function app_private.validate_revenue_item_links() from public,anon,authenticated;
revoke all on function app_private.refresh_revenue_batch_totals() from public,anon,authenticated;
revoke all on function app_private.validate_producer_payout() from public,anon,authenticated;
revoke all on function app_private.guard_revenue_batch_lock() from public,anon,authenticated;
revoke all on function app_private.guard_revenue_item_lock() from public,anon,authenticated;
revoke all on function app_private.guard_paid_payout_lock() from public,anon,authenticated;
commit;
