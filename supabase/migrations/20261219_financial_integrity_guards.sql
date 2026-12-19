-- VizoraMax Short: cross-record financial integrity guards
-- Prevent trusted backend mistakes from attaching a producer's revenue lines
-- or payouts to another producer's batch/series, or overpaying a batch.

begin;

create or replace function public.validate_producer_revenue_item_links()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_batch_producer uuid;
  v_batch_currency char(3);
  v_series_producer uuid;
begin
  select b.producer_id, b.currency
    into v_batch_producer, v_batch_currency
  from public.producer_revenue_batches b
  where b.id = new.batch_id
  for key share;

  if v_batch_producer is null then
    raise exception 'Revenue batch does not exist';
  end if;

  if new.producer_id is distinct from v_batch_producer
     or new.currency is distinct from v_batch_currency then
    raise exception 'Revenue item producer/currency must match its batch';
  end if;

  if new.series_id is not null then
    select s.producer_id into v_series_producer
    from public.series s
    where s.id = new.series_id
    for key share;

    if v_series_producer is null or v_series_producer is distinct from new.producer_id then
      raise exception 'Revenue item series must belong to the same producer';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists validate_producer_revenue_item_links
  on public.producer_revenue_items;
create trigger validate_producer_revenue_item_links
before insert or update of batch_id, producer_id, series_id, currency
on public.producer_revenue_items
for each row execute function public.validate_producer_revenue_item_links();

create or replace function public.validate_producer_payout_links_and_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_batch_producer uuid;
  v_batch_currency char(3);
  v_batch_amount numeric(14,2);
  v_batch_status text;
  v_reserved numeric(14,2);
begin
  select b.producer_id, b.currency, b.producer_amount, b.status
    into v_batch_producer, v_batch_currency, v_batch_amount, v_batch_status
  from public.producer_revenue_batches b
  where b.id = new.batch_id
  for update;

  if v_batch_producer is null then
    raise exception 'Revenue batch does not exist';
  end if;

  if new.producer_id is distinct from v_batch_producer
     or new.currency is distinct from v_batch_currency then
    raise exception 'Payout producer/currency must match its batch';
  end if;

  if v_batch_status not in ('approved', 'paid') then
    raise exception 'Payouts require an approved revenue batch';
  end if;

  select coalesce(sum(p.amount), 0)
    into v_reserved
  from public.producer_payouts p
  where p.batch_id = new.batch_id
    and p.id is distinct from new.id
    and p.payout_status not in ('failed', 'cancelled');

  if v_reserved + new.amount > v_batch_amount then
    raise exception 'Total reserved payouts cannot exceed the producer batch amount';
  end if;

  return new;
end;
$$;

drop trigger if exists validate_producer_payout_links_and_limit
  on public.producer_payouts;
create trigger validate_producer_payout_links_and_limit
before insert or update of batch_id, producer_id, amount, currency, payout_status
on public.producer_payouts
for each row execute function public.validate_producer_payout_links_and_limit();

revoke all on function public.validate_producer_revenue_item_links() from public, anon, authenticated;
revoke all on function public.validate_producer_payout_links_and_limit() from public, anon, authenticated;


-- A later reconciliation edit must not reduce a batch below payouts already
-- reserved or invalidate producer/currency links.
create or replace function public.prevent_batch_financial_link_breakage()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reserved numeric(14,2);
begin
  if new.producer_id is distinct from old.producer_id
     or new.currency is distinct from old.currency then
    if exists (
      select 1 from public.producer_revenue_items i
      where i.batch_id = old.id
        and (i.producer_id is distinct from new.producer_id
             or i.currency is distinct from new.currency)
    ) or exists (
      select 1 from public.producer_payouts p
      where p.batch_id = old.id
        and (p.producer_id is distinct from new.producer_id
             or p.currency is distinct from new.currency)
    ) then
      raise exception 'Batch producer/currency cannot change while linked records exist';
    end if;
  end if;

  select coalesce(sum(p.amount), 0)
    into v_reserved
  from public.producer_payouts p
  where p.batch_id = old.id
    and p.payout_status not in ('failed', 'cancelled');

  if new.producer_amount < v_reserved then
    raise exception 'Batch producer amount cannot be lower than reserved payouts';
  end if;

  return new;
end;
$$;

drop trigger if exists prevent_batch_financial_link_breakage
  on public.producer_revenue_batches;
create trigger prevent_batch_financial_link_breakage
before update of producer_id, currency, producer_amount
on public.producer_revenue_batches
for each row execute function public.prevent_batch_financial_link_breakage();

revoke all on function public.prevent_batch_financial_link_breakage() from public, anon, authenticated;

commit;
