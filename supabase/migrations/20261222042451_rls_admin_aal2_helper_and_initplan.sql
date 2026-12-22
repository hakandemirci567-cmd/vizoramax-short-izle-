create or replace function app_private.is_admin_aal2()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select app_private.is_admin()
     and ((select auth.jwt()) ->> 'aal') = 'aal2';
$function$;

revoke all on function app_private.is_admin_aal2() from public, anon;
grant execute on function app_private.is_admin_aal2() to authenticated;

alter policy "active ads readable" on public.ad_campaigns
using (
  (
    active = true
    and (starts_at is null or starts_at <= now())
    and (ends_at is null or ends_at > now())
  )
  or (select app_private.is_admin_aal2())
);
alter policy ad_campaigns_admin_insert on public.ad_campaigns
with check ((select app_private.is_admin_aal2()));
alter policy ad_campaigns_admin_update on public.ad_campaigns
using ((select app_private.is_admin_aal2()))
with check ((select app_private.is_admin_aal2()));
alter policy ad_campaigns_admin_delete on public.ad_campaigns
using ((select app_private.is_admin_aal2()));

alter policy brand_partners_public_read on public.brand_partners
using (
  (is_active = true and permission_confirmed = true)
  or (select app_private.is_admin_aal2())
);
alter policy brand_partners_admin_insert on public.brand_partners
with check ((select app_private.is_admin_aal2()));
alter policy brand_partners_admin_update on public.brand_partners
using ((select app_private.is_admin_aal2()))
with check ((select app_private.is_admin_aal2()));
alter policy brand_partners_admin_delete on public.brand_partners
using ((select app_private.is_admin_aal2()));

alter policy "published episodes visible" on public.episodes
using (
  (
    status = 'published'
    and exists (
      select 1 from public.series s
      where s.id = episodes.series_id and s.status = 'published'
    )
  )
  or exists (
    select 1
    from public.series s
    join public.producer_profiles p on p.id = s.producer_id
    where s.id = episodes.series_id and p.user_id = (select auth.uid())
  )
  or (select app_private.is_admin_aal2())
);
alter policy episodes_admin_insert on public.episodes
with check ((select app_private.is_admin_aal2()));
alter policy episodes_admin_update on public.episodes
using ((select app_private.is_admin_aal2()))
with check ((select app_private.is_admin_aal2()));
alter policy episodes_admin_delete on public.episodes
using ((select app_private.is_admin_aal2()));

alter policy license_agreements_owner_admin_read on public.license_agreements
using (
  (select app_private.is_admin_aal2())
  or exists (
    select 1 from public.producer_profiles p
    where p.id = license_agreements.producer_id and p.user_id = (select auth.uid())
  )
);
alter policy license_agreements_admin_insert on public.license_agreements
with check ((select app_private.is_admin_aal2()));
alter policy license_agreements_admin_update on public.license_agreements
using ((select app_private.is_admin_aal2()))
with check ((select app_private.is_admin_aal2()));
alter policy license_agreements_admin_delete on public.license_agreements
using ((select app_private.is_admin_aal2()));

alter policy partner_applications_owner_read on public.partner_applications
using (
  (select auth.uid()) = user_id
  or (select app_private.is_admin_aal2())
);
alter policy partner_applications_admin_update on public.partner_applications
using ((select app_private.is_admin_aal2()))
with check ((select app_private.is_admin_aal2()));

alter policy "admin reads payment events" on public.payment_events
using ((select app_private.is_admin_aal2()));
alter policy "user reads own playback events" on public.playback_events
using (
  user_id = (select auth.uid())
  or (select app_private.is_admin_aal2())
);

alter policy producer_profiles_owner_admin_read on public.producer_profiles
using (
  user_id = (select auth.uid())
  or (select app_private.is_admin_aal2())
);
alter policy producer_profiles_admin_insert on public.producer_profiles
with check ((select app_private.is_admin_aal2()));
alter policy producer_profiles_admin_update on public.producer_profiles
using ((select app_private.is_admin_aal2()))
with check ((select app_private.is_admin_aal2()));
alter policy producer_profiles_admin_delete on public.producer_profiles
using ((select app_private.is_admin_aal2()));

alter policy producer_payouts_read_owner_admin on public.producer_payouts
using (
  (select app_private.is_admin_aal2())
  or exists (
    select 1 from public.producer_profiles p
    where p.id = producer_payouts.producer_id and p.user_id = (select auth.uid())
  )
);
alter policy producer_revenue_batches_read_owner_admin on public.producer_revenue_batches
using (
  (select app_private.is_admin_aal2())
  or exists (
    select 1 from public.producer_profiles p
    where p.id = producer_revenue_batches.producer_id and p.user_id = (select auth.uid())
  )
);
alter policy producer_revenue_items_read_owner_admin on public.producer_revenue_items
using (
  (select app_private.is_admin_aal2())
  or exists (
    select 1 from public.producer_profiles p
    where p.id = producer_revenue_items.producer_id and p.user_id = (select auth.uid())
  )
);

alter policy "profile read own or admin" on public.profiles
using (
  id = (select auth.uid())
  or (select app_private.is_admin_aal2())
);

alter policy "published series visible" on public.series
using (
  status = 'published'
  or exists (
    select 1 from public.producer_profiles p
    where p.id = series.producer_id and p.user_id = (select auth.uid())
  )
  or (select app_private.is_admin_aal2())
);
alter policy series_admin_insert on public.series
with check ((select app_private.is_admin_aal2()));
alter policy series_admin_update on public.series
using ((select app_private.is_admin_aal2()))
with check ((select app_private.is_admin_aal2()));
alter policy series_admin_delete on public.series
using ((select app_private.is_admin_aal2()));

alter policy "user reads own subscription" on public.subscriptions
using (
  user_id = (select auth.uid())
  or (select app_private.is_admin_aal2())
);
alter policy "roles admin read" on public.user_roles
using ((select app_private.is_admin_aal2()));
