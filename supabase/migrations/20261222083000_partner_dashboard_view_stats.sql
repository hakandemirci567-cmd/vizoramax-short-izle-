-- Partner dashboard: expose only per-series aggregate viewing metrics to the owning partner.
-- The view intentionally returns aggregate counts only; it does not expose playback event rows or viewer identities.
begin;

create or replace view public.producer_series_view_stats
with (security_barrier=true) as
select
  s.id as series_id,
  s.title as series_title,
  s.status as series_status,
  count(distinct e.id)::bigint as episode_count,
  count(pe.id) filter (where pe.event_type='play')::bigint as play_starts,
  count(pe.id) filter (where pe.event_type='complete')::bigint as completed_plays,
  count(pe.id) filter (where pe.event_type='ad_impression')::bigint as ad_impressions,
  count(pe.id) filter (where pe.event_type='ad_click')::bigint as ad_clicks,
  count(pe.id) filter (where pe.event_type='play' and pe.created_at >= date_trunc('month',now()))::bigint as month_play_starts
from public.series s
join public.producer_profiles owner_profile
  on owner_profile.id=s.producer_id
 and owner_profile.user_id=(select auth.uid())
left join public.episodes e on e.series_id=s.id
left join public.playback_events pe on pe.episode_id=e.id
group by s.id,s.title,s.status;

grant select on public.producer_series_view_stats to authenticated;
commit;
