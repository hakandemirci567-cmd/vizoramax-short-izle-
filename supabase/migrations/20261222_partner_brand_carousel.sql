-- VizoraMax Short: verified partner-brand carousel
-- Apply only after checking the target database and reviewing this migration.
-- Public visibility requires both active status and confirmed brand-use permission.

begin;

-- Fail before changing anything if the admin authorization function is absent.
do $$
begin
  if to_regprocedure('public.is_admin()') is null then
    raise exception 'Required function public.is_admin() is missing; apply and verify the admin security migration first.';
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
  using (public.is_admin())
  with check (public.is_admin());

comment on table public.brand_partners is
  'Public carousel of partner brands; public visibility requires active status and confirmed brand-use permission.';
comment on column public.brand_partners.permission_confirmed is
  'Must be true only after written permission / active partnership rights are verified.';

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

drop trigger if exists brand_partners_set_updated_at on public.brand_partners;
create trigger brand_partners_set_updated_at
before update on public.brand_partners
for each row execute function public.set_brand_partners_updated_at();

commit;
