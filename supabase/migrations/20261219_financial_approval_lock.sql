-- VizoraMax Short: freeze approved financial calculations and paid records.
-- Approved statements remain readable and payable, but their source amounts and
-- allocation lines cannot be silently rewritten after approval.

begin;

create or replace function public.guard_revenue_batch_after_approval()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.status in ('approved', 'paid', 'void') then
    if row(
      new.producer_id, new.period_start, new.period_end, new.currency,
      new.source_gross_amount, new.refunds_and_chargebacks,
      new.verified_direct_fees, new.applicable_indirect_taxes,
      new.eligible_revenue_amount, new.platform_share_percent,
      new.producer_share_percent, new.platform_amount, new.producer_amount,
      new.calculation_version, new.reconciliation_notes
    ) is distinct from row(
      old.producer_id, old.period_start, old.period_end, old.currency,
      old.source_gross_amount, old.refunds_and_chargebacks,
      old.verified_direct_fees, old.applicable_indirect_taxes,
      old.eligible_revenue_amount, old.platform_share_percent,
      old.producer_share_percent, old.platform_amount, old.producer_amount,
      old.calculation_version, old.reconciliation_notes
    ) then
      raise exception 'Approved revenue batch financial details are immutable';
    end if;
  end if;

  if old.status = 'paid' and new.status <> 'paid' then
    raise exception 'Paid revenue batch status is final';
  end if;

  return new;
end;
$$;

drop trigger if exists guard_revenue_batch_after_approval
  on public.producer_revenue_batches;
create trigger guard_revenue_batch_after_approval
before update on public.producer_revenue_batches
for each row execute function public.guard_revenue_batch_after_approval();

create or replace function public.guard_revenue_item_after_approval()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  if tg_op <> 'INSERT' then
    select b.status into v_status
    from public.producer_revenue_batches b
    where b.id = old.batch_id
    for update;

    if v_status in ('approved', 'paid', 'void') then
      raise exception 'Revenue items in an approved batch are immutable';
    end if;
  end if;

  if tg_op <> 'DELETE' then
    select b.status into v_status
    from public.producer_revenue_batches b
    where b.id = new.batch_id
    for update;

    if v_status in ('approved', 'paid', 'void') then
      raise exception 'Revenue items cannot be added to or moved into a locked batch';
    end if;
    return new;
  end if;

  return old;
end;
$$;

drop trigger if exists guard_revenue_item_after_approval
  on public.producer_revenue_items;
create trigger guard_revenue_item_after_approval
before insert or update or delete on public.producer_revenue_items
for each row execute function public.guard_revenue_item_after_approval();

create or replace function public.guard_paid_payout_immutability()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.payout_status = 'paid' and row(
    new.producer_id, new.batch_id, new.amount, new.currency,
    new.payment_provider, new.external_payment_reference,
    new.paid_at
  ) is distinct from row(
    old.producer_id, old.batch_id, old.amount, old.currency,
    old.payment_provider, old.external_payment_reference,
    old.paid_at
  ) then
    raise exception 'Paid payout financial and payment references are immutable';
  end if;

  if old.payout_status = 'paid' and new.payout_status <> 'paid' then
    raise exception 'Paid payout status is final';
  end if;

  return new;
end;
$$;

drop trigger if exists guard_paid_payout_immutability
  on public.producer_payouts;
create trigger guard_paid_payout_immutability
before update on public.producer_payouts
for each row execute function public.guard_paid_payout_immutability();

revoke all on function public.guard_revenue_batch_after_approval() from public, anon, authenticated;
revoke all on function public.guard_revenue_item_after_approval() from public, anon, authenticated;
revoke all on function public.guard_paid_payout_immutability() from public, anon, authenticated;

commit;
