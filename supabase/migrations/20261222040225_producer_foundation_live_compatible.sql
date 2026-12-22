-- VizoraMax Short: producer foundation adapted to the live database.
-- Existing user, series and episode rows are preserved.
-- Producers cannot self-approve, publish, or write financial records.

begin;

create table if not exists public.producer_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete restrict,
  studio_name text not null check (length(trim(studio_name)) between 2 and 160),
  contact_email text,
  legal_name text,
  account_status text not null default 'pending'
    check (account_status in ('pending','active','suspended','rejected')),
  verification_notes text,
  verified_at timestamptz,
  verified_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((account_status <> 'active') or (verified_at is not null and verified_by is not null))
);

create table if not exists public.license_agreements (
  id uuid primary key default gen_random_uuid(),
  producer_id uuid not null references public.producer_profiles(id) on delete restrict,
  series_id uuid references public.series(id) on delete restrict,
  agreement_status text not null default 'draft'
    check (agreement_status in ('draft','under_review','active','expired','terminated')),
  territories text[] not null default '{}',
  rights_granted text[] not null default '{}',
  exclusive boolean not null default false,
  start_date date,
  end_date date,
  revenue_share_percent numeric(5,2) not null default 40
    check (revenue_share_percent between 0 and 100),
  platform_share_percent numeric(5,2) not null default 60
    check (platform_share_percent between 0 and 100),
  currency char(3) not null default 'TRY',
  terms_document_path text,
  external_contract_reference text,
  signed_at timestamptz,
  approved_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (round(revenue_share_percent + platform_share_percent, 2) = 100),
  check (end_date is null or start_date is null or end_date >= start_date),
  check (agreement_status <> 'active' or signed_at is not null)
);

alter table public.series
  add column if not exists producer_id uuid
    references public.producer_profiles(id) on delete restrict,
  add column if not exists content_type text not null default 'partner',
  add column if not exists original_language text not null default 'tr';

alter table public.series
  drop constraint if exists series_status_check;
alter table public.series
  add constraint series_status_check
  check (status in ('draft','review','published','archived'));

alter table public.episodes
  drop constraint if exists episodes_status_check;
alter table public.episodes
  add constraint episodes_status_check
  check (status in ('draft','review','published','archived'));

alter table public.series
  add constraint series_content_type_check
  check (content_type in ('original','partner','co_production'));

create index if not exists idx_producer_profiles_status
  on public.producer_profiles(account_status, created_at desc);
create index if not exists idx_series_producer_status
  on public.series(producer_id, status, created_at desc);
create index if not exists idx_license_agreements_producer_status
  on public.license_agreements(producer_id, agreement_status);
create index if not exists idx_license_agreements_series
  on public.license_agreements(series_id);

alter table public.producer_profiles enable row level security;
alter table public.license_agreements enable row level security;

drop policy if exists producer_profiles_owner_admin_read on public.producer_profiles;
create policy producer_profiles_owner_admin_read
  on public.producer_profiles for select to authenticated
  using (user_id = (select auth.uid()) or app_private.is_admin());

drop policy if exists producer_profiles_admin_manage on public.producer_profiles;
create policy producer_profiles_admin_manage
  on public.producer_profiles for all to authenticated
  using (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2')
  with check (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2');

drop policy if exists license_agreements_owner_admin_read on public.license_agreements;
create policy license_agreements_owner_admin_read
  on public.license_agreements for select to authenticated
  using (
    app_private.is_admin()
    or exists (
      select 1 from public.producer_profiles p
      where p.id = license_agreements.producer_id
        and p.user_id = (select auth.uid())
    )
  );

drop policy if exists license_agreements_admin_manage on public.license_agreements;
create policy license_agreements_admin_manage
  on public.license_agreements for all to authenticated
  using (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2')
  with check (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2');

drop policy if exists series_producer_owner_read on public.series;
create policy series_producer_owner_read
  on public.series for select to authenticated
  using (
    producer_id is not null
    and exists (
      select 1 from public.producer_profiles p
      where p.id = series.producer_id
        and p.user_id = (select auth.uid())
    )
  );

drop policy if exists episodes_producer_owner_read on public.episodes;
create policy episodes_producer_owner_read
  on public.episodes for select to authenticated
  using (
    exists (
      select 1 from public.series s
      join public.producer_profiles p on p.id = s.producer_id
      where s.id = episodes.series_id
        and p.user_id = (select auth.uid())
    )
  );

-- Keep the public API read-only for catalog tables. Authenticated writes remain
-- governed by the existing administrator-only RLS policies.
revoke insert, update, delete, truncate, references, trigger
  on public.series, public.episodes
  from anon;
grant select on public.series, public.episodes to anon;
grant select, insert, update, delete on public.series, public.episodes to authenticated;

revoke all on public.producer_profiles, public.license_agreements from anon;
grant select on public.producer_profiles, public.license_agreements to authenticated;
grant insert, update, delete on public.producer_profiles, public.license_agreements to authenticated;

commit;