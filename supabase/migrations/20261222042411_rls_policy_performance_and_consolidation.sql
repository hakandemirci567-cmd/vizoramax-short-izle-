-- Consolidate SELECT policies and evaluate auth helpers once per statement.
-- ad_campaigns
drop policy if exists "admin manages ads" on public.ad_campaigns;
drop policy if exists "active ads readable" on public.ad_campaigns;
create policy "active ads readable" on public.ad_campaigns
for select to anon, authenticated
using (
  (
    active = true
    and (starts_at is null or starts_at <= now())
    and (ends_at is null or ends_at > now())
  )
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);
create policy ad_campaigns_admin_insert on public.ad_campaigns
for insert to authenticated
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy ad_campaigns_admin_update on public.ad_campaigns
for update to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy ad_campaigns_admin_delete on public.ad_campaigns
for delete to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- brand_partners
drop policy if exists brand_partners_admin_manage on public.brand_partners;
drop policy if exists brand_partners_public_read on public.brand_partners;
create policy brand_partners_public_read on public.brand_partners
for select to anon, authenticated
using (
  (is_active = true and permission_confirmed = true)
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);
create policy brand_partners_admin_insert on public.brand_partners
for insert to authenticated
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy brand_partners_admin_update on public.brand_partners
for update to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy brand_partners_admin_delete on public.brand_partners
for delete to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- episodes: combine public, owner and MFA-admin reads.
drop policy if exists "admin manages episodes" on public.episodes;
drop policy if exists "published episodes visible" on public.episodes;
drop policy if exists episodes_producer_owner_read on public.episodes;
create policy "published episodes visible" on public.episodes
for select to anon, authenticated
using (
  (
    status = 'published'
    and exists (
      select 1 from public.series s
      where s.id = episodes.series_id and s.status = 'published'
    )
  )
  or exists (
    select 1 from public.series s
    join public.producer_profiles p on p.id = s.producer_id
    where s.id = episodes.series_id and p.user_id = (select auth.uid())
  )
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);
create policy episodes_admin_insert on public.episodes
for insert to authenticated
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy episodes_admin_update on public.episodes
for update to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy episodes_admin_delete on public.episodes
for delete to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- license_agreements
drop policy if exists license_agreements_admin_manage on public.license_agreements;
drop policy if exists license_agreements_owner_admin_read on public.license_agreements;
create policy license_agreements_owner_admin_read on public.license_agreements
for select to authenticated
using (
  ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
  or exists (
    select 1 from public.producer_profiles p
    where p.id = license_agreements.producer_id and p.user_id = (select auth.uid())
  )
);
create policy license_agreements_admin_insert on public.license_agreements
for insert to authenticated
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy license_agreements_admin_update on public.license_agreements
for update to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy license_agreements_admin_delete on public.license_agreements
for delete to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- partner_applications
drop policy if exists partner_applications_admin_manage on public.partner_applications;
drop policy if exists partner_applications_owner_read on public.partner_applications;
create policy partner_applications_owner_read on public.partner_applications
for select to authenticated
using (
  (select auth.uid()) = user_id
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);
create policy partner_applications_admin_update on public.partner_applications
for update to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- payment_events
drop policy if exists "admin reads payment events" on public.payment_events;
create policy "admin reads payment events" on public.payment_events
for select to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- playback_events
drop policy if exists "user reads own playback events" on public.playback_events;
create policy "user reads own playback events" on public.playback_events
for select to authenticated
using (
  user_id = (select auth.uid())
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);

-- producer_profiles
drop policy if exists producer_profiles_admin_manage on public.producer_profiles;
drop policy if exists producer_profiles_owner_admin_read on public.producer_profiles;
create policy producer_profiles_owner_admin_read on public.producer_profiles
for select to authenticated
using (
  user_id = (select auth.uid())
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);
create policy producer_profiles_admin_insert on public.producer_profiles
for insert to authenticated
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy producer_profiles_admin_update on public.producer_profiles
for update to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy producer_profiles_admin_delete on public.producer_profiles
for delete to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- payout and revenue policies
drop policy if exists producer_payouts_read_owner_admin on public.producer_payouts;
create policy producer_payouts_read_owner_admin on public.producer_payouts
for select to authenticated
using (
  ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
  or exists (
    select 1 from public.producer_profiles p
    where p.id = producer_payouts.producer_id and p.user_id = (select auth.uid())
  )
);
drop policy if exists producer_revenue_batches_read_owner_admin on public.producer_revenue_batches;
create policy producer_revenue_batches_read_owner_admin on public.producer_revenue_batches
for select to authenticated
using (
  ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
  or exists (
    select 1 from public.producer_profiles p
    where p.id = producer_revenue_batches.producer_id and p.user_id = (select auth.uid())
  )
);
drop policy if exists producer_revenue_items_read_owner_admin on public.producer_revenue_items;
create policy producer_revenue_items_read_owner_admin on public.producer_revenue_items
for select to authenticated
using (
  ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
  or exists (
    select 1 from public.producer_profiles p
    where p.id = producer_revenue_items.producer_id and p.user_id = (select auth.uid())
  )
);

-- profiles
drop policy if exists "profile read own or admin" on public.profiles;
create policy "profile read own or admin" on public.profiles
for select to authenticated
using (
  id = (select auth.uid())
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);

-- series: combine public, owner and MFA-admin reads.
drop policy if exists "admin manages series" on public.series;
drop policy if exists "published series visible" on public.series;
drop policy if exists series_producer_owner_read on public.series;
create policy "published series visible" on public.series
for select to anon, authenticated
using (
  status = 'published'
  or exists (
    select 1 from public.producer_profiles p
    where p.id = series.producer_id and p.user_id = (select auth.uid())
  )
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);
create policy series_admin_insert on public.series
for insert to authenticated
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy series_admin_update on public.series
for update to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
with check ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
create policy series_admin_delete on public.series
for delete to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');

-- subscriptions and roles
drop policy if exists "user reads own subscription" on public.subscriptions;
create policy "user reads own subscription" on public.subscriptions
for select to authenticated
using (
  user_id = (select auth.uid())
  or ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2')
);
drop policy if exists "roles admin read" on public.user_roles;
create policy "roles admin read" on public.user_roles
for select to authenticated
using ((select app_private.is_admin()) and (select auth.jwt() ->> 'aal') = 'aal2');
