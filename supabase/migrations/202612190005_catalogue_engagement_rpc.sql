-- Batch public engagement reads for catalogue cards.
-- Returns zero counts for published series with no qualified views yet.

create or replace function public.get_catalogue_engagement(
  p_series_ids uuid[]
)
returns table (
  series_id uuid,
  total_views bigint,
  active_viewers bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_series_ids is null or cardinality(p_series_ids) = 0 then
    return;
  end if;

  if cardinality(p_series_ids) > 100 then
    raise exception 'At most 100 series may be requested';
  end if;

  return query
  select
    s.id,
    coalesce(views.total_views, 0)::bigint,
    coalesce(active.active_viewers, 0)::bigint
  from public.series s
  left join lateral (
    select count(*)::bigint as total_views
    from public.episode_view_events ev
    where ev.series_id = s.id
  ) views on true
  left join lateral (
    select count(distinct vs.session_id)::bigint as active_viewers
    from public.episode_view_sessions vs
    where vs.series_id = s.id
      and vs.last_seen_at >= now() - interval '90 seconds'
  ) active on true
  where s.status = 'published'
    and s.id = any(p_series_ids);
end;
$$;

revoke all on function public.get_catalogue_engagement(uuid[]) from public;
grant execute on function public.get_catalogue_engagement(uuid[]) to anon, authenticated;
