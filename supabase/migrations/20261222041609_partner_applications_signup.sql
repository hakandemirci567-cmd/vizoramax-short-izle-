create table if not exists public.partner_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  studio_name text not null check (char_length(btrim(studio_name)) between 2 and 160),
  legal_name text,
  contact_email text not null,
  phone text,
  website_url text check (website_url is null or website_url ~ '^https?://'),
  application_note text,
  application_status text not null default 'pending'
    check (application_status in ('pending','under_review','approved','rejected')),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id),
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.partner_applications enable row level security;
revoke all on public.partner_applications from anon, authenticated;
grant select, insert on public.partner_applications to authenticated;

create policy partner_applications_owner_read
on public.partner_applications for select to authenticated
using (((select auth.uid()) = user_id) or (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2'));

create policy partner_applications_owner_insert
on public.partner_applications for insert to authenticated
with check ((select auth.uid()) = user_id and application_status = 'pending'
  and reviewed_at is null and reviewed_by is null and review_note is null);

create policy partner_applications_admin_manage
on public.partner_applications for all to authenticated
using (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2')
with check (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2');

comment on table public.partner_applications is
'Self-service creator/studio applications. Applicants can submit and read only their own application; admin review requires MFA AAL2.';