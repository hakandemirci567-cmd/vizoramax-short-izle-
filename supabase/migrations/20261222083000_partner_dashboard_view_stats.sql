-- Partner dashboard: expose only per-series aggregate viewing metrics to the owning partner.
-- Public RPC is SECURITY INVOKER; its SECURITY DEFINER implementation lives in non-exposed app_private.
begin;

drop view if exists public.producer_series_view_stats;

create or replace function app_private.get_producer_series_view_stats()
returns table (
  series_id uuid,
  series_title text,
  series_status text,
  episode_count bigint,
  play_starts bigint,
  completed_plays bigint,
  ad_impressions bigint,
  ad_clicks bigint,
  month_play_starts bigint
)
language sql stable security definer set search_path=''
as $$
  select s.id,s.title,s.status,
    count(distinct e.id)::bigint,
    count(pe.id) filter (where pe.event_type='play')::bigint,
    count(pe.id) filter (where pe.event_type='complete')::bigint,
    count(pe.id) filter (where pe.event_type='ad_impression')::bigint,
    count(pe.id) filter (where pe.event_type='ad_click')::bigint,
    count(pe.id) filter (where pe.event_type='play' and pe.created_at>=date_trunc('month',now()))::bigint
  from public.series s
  join public.producer_profiles p on p.id=s.producer_id
  left join public.episodes e on e.series_id=s.id
  left join public.playback_events pe on pe.episode_id=e.id
  where p.user_id=(select auth.uid())
  group by s.id,s.title,s.status;
$$;

revoke all on function app_private.get_producer_series_view_stats() from public,anon;
grant usage on schema app_private to authenticated;
grant execute on function app_private.get_producer_series_view_stats() to authenticated;

create or replace function public.producer_series_view_stats()
returns table (
  series_id uuid,
  series_title text,
  series_status text,
  episode_count bigint,
  play_starts bigint,
  completed_plays bigint,
  ad_impressions bigint,
  ad_clicks bigint,
  month_play_starts bigint
)
language sql stable security invoker set search_path=''
as $$
  select * from app_private.get_producer_series_view_stats();
$$;

revoke all on function public.producer_series_view_stats() from public,anon;
grant execute on function public.producer_series_view_stats() to authenticated;
commit;
