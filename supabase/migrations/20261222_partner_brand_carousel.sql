-- VizoraMax Short: verified partner-brand carousel
-- Compatible with the live VizoraMax-izle authorization helper.
-- Public visibility requires an active partnership and confirmed brand-use permission.
-- Admin writes require both the database admin role and Supabase MFA AAL2.

begin;

do $$
begin
  if to_regprocedure('app_private.is_admin()') is null then
    raise exception 'Required function app_private.is_admin() is missing; no changes applied.';
  end if;
  if not has_schema_privilege('authenticated', 'app_private', 'USAGE') then
    raise exception 'authenticated role lacks USAGE on app_private; review schema grants before applying.';
  end if;
end;
$$;

create table if not exists public.brand_partners (
  id uuid primary key default gen_random_uuid(),
  display_name text not null check (length(trim(display_name)) between 1 and 120),
  logo_path text,
  website_url text,
  display_order integer not null default 0,
  is_active boolean not null default false,
  permission_confirmed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint brand_partners_website_http
    check (website_url is null or website_url ~ '^https?://')
);

create index if not exists idx_brand_partners_public_order
  on public.brand_partners (display_order, display_name)
  where is_active = true and permission_confirmed = true;

alter table public.brand_partners enable row level security;

drop policy if exists brand_partners_public_read on public.brand_partners;
create policy brand_partners_public_read
  on public.brand_partners
  for select
  to anon, authenticated
  using (is_active = true and permission_confirmed = true);

drop policy if exists brand_partners_admin_manage on public.brand_partners;
create policy brand_partners_admin_manage
  on public.brand_partners
  for all
  to authenticated
  using (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
  with check (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  );

comment on table public.brand_partners is
  'Public carousel of partner brands; public visibility requires active status and confirmed brand-use permission.';
comment on column public.brand_partners.permission_confirmed is
  'Must be true only after written permission / active partnership rights are verified.';

revoke all on public.brand_partners from anon, authenticated;
grant select on public.brand_partners to anon, authenticated;
grant insert, update, delete on public.brand_partners to authenticated;

create or replace function public.set_brand_partners_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

revoke all on function public.set_brand_partners_updated_at() from public, anon, authenticated;

drop trigger if exists brand_partners_set_updated_at on public.brand_partners;
create trigger brand_partners_set_updated_at
before update on public.brand_partners
for each row execute function public.set_brand_partners_updated_at();

commit;
