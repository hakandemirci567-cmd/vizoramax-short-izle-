-- Reduce anonymous API grants to the minimum required for public browsing.
revoke all privileges on all tables in schema public from anon;
grant select on table
  public.ad_campaigns,
  public.brand_partners,
  public.episodes,
  public.series
to anon;

-- All administrative access to private data/content requires MFA AAL2.
drop policy if exists "admin manages ads" on public.ad_campaigns;
create policy "admin manages ads" on public.ad_campaigns
for all to authenticated
using (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2')
with check (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2');

drop policy if exists "admin manages episodes" on public.episodes;
create policy "admin manages episodes" on public.episodes
for all to authenticated
using (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2')
with check (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2');

drop policy if exists "published episodes visible" on public.episodes;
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
  or (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
);

drop policy if exists license_agreements_owner_admin_read on public.license_agreements;
create policy license_agreements_owner_admin_read on public.license_agreements
for select to authenticated
using (
  (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
  or exists (
    select 1 from public.producer_profiles p
    where p.id = license_agreements.producer_id
      and p.user_id = (select auth.uid())
  )
);

drop policy if exists "admin reads payment events" on public.payment_events;
create policy "admin reads payment events" on public.payment_events
for select to authenticated
using (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2');

drop policy if exists "user reads own playback events" on public.playback_events;
create policy "user reads own playback events" on public.playback_events
for select to authenticated
using (
  user_id = (select auth.uid())
  or (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
);

drop policy if exists "profile read own or admin" on public.profiles;
create policy "profile read own or admin" on public.profiles
for select to authenticated
using (
  id = (select auth.uid())
  or (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
);

drop policy if exists "admin manages series" on public.series;
create policy "admin manages series" on public.series
for all to authenticated
using (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2')
with check (app_private.is_admin() and (select auth.jwt() ->> 'aal') = 'aal2');

drop policy if exists "published series visible" on public.series;
create policy "published series visible" on public.series
for select to anon, authenticated
using (
  status = 'published'
  or (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
);

drop policy if exists "user reads own subscription" on public.subscriptions;
create policy "user reads own subscription" on public.subscriptions
for select to authenticated
using (
  user_id = (select auth.uid())
  or (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
);

drop policy if exists "roles admin read" on public.user_roles;
create policy "roles admin read" on public.user_roles
for select to authenticated
using (
  app_private.is_admin()
  and (select auth.jwt() ->> 'aal') = 'aal2'
);
