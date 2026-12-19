-- VizoraMax Short: require MFA (AAL2) for interactive administrator access.
-- Admin role is read only from trusted app_metadata, never user-editable metadata.
-- Service-role server jobs bypass RLS as designed; never expose service_role keys.

begin;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    coalesce(auth.jwt() -> 'app_metadata' ->> 'role' = 'admin', false)
    and coalesce(auth.jwt() ->> 'aal' = 'aal2', false);
$$;

-- Explicitly deny browser/mobile clients direct mutation of financial records.
-- Trusted server-side jobs use the service_role key in a protected environment.
revoke insert, update, delete, truncate, references, trigger
  on public.producer_revenue_batches,
     public.producer_revenue_items,
     public.producer_payouts,
     public.producer_ledger
  from anon, authenticated;

grant select
  on public.producer_revenue_batches,
     public.producer_revenue_items,
     public.producer_payouts,
     public.producer_ledger
  to authenticated;

-- Audit log writes are server-only; admins with AAL2 can read via existing RLS.
revoke insert, update, delete, truncate, references, trigger
  on public.audit_logs
  from anon, authenticated;

commit;
