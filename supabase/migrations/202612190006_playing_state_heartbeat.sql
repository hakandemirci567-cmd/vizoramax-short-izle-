-- Track whether the last heartbeat represented active playback.
-- This prevents short pauses/background gaps from being counted as watch time.

alter table public.episode_view_sessions
  add column if not exists is_playing boolean not null default false;

drop function if exists public.heartbeat_episode_view(uuid, uuid);

create or replace function public.heartbeat_episode_view(
  p_episode_id uuid,
  p_session_id uuid,
  p_is_playing boolean default true
)
returns table (
  total_views bigint,
  active_viewers bigint,
  qualified boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_series_id uuid;
  v_active_seconds integer;
  v_qualified_at timestamptz;
begin
  if p_episode_id is null or p_session_id is null or p_is_playing is null then
    raise exception 'episode_id, session_id and is_playing are required';
  end if;

  select e.series_id
    into v_series_id
  from public.episodes e
  join public.series s on s.id = e.series_id
  where e.id = p_episode_id
    and e.status = 'published'
    and s.status = 'published';

  if v_series_id is null then
    raise exception 'Published episode not found';
  end if;

  insert into public.episode_view_sessions (
    session_id, episode_id, series_id, viewer_id,
    started_at, last_seen_at, active_seconds, is_playing
  )
  values (
    p_session_id, p_episode_id, v_series_id, auth.uid(),
    now(), now(), 0, p_is_playing
  )
  on conflict (session_id, episode_id) do update
    set active_seconds = case
          when public.episode_view_sessions.is_playing
           and public.episode_view_sessions.last_seen_at >= now() - interval '45 seconds'
          then public.episode_view_sessions.active_seconds
            + least(
                greatest(
                  extract(epoch from (now() - public.episode_view_sessions.last_seen_at))::integer,
                  0
                ),
                45
              )
          else public.episode_view_sessions.active_seconds
        end,
        last_seen_at = now(),
        is_playing = excluded.is_playing,
        viewer_id = coalesce(public.episode_view_sessions.viewer_id, excluded.viewer_id);

  select active_seconds, qualified_at
    into v_active_seconds, v_qualified_at
  from public.episode_view_sessions
  where session_id = p_session_id
    and episode_id = p_episode_id
  for update;

  if v_qualified_at is null and v_active_seconds >= 30 then
    update public.episode_view_sessions
       set qualified_at = now()
     where session_id = p_session_id
       and episode_id = p_episode_id
       and qualified_at is null;

    insert into public.episode_view_events (
      episode_id, series_id, session_id, viewer_id, view_day
    )
    values (
      p_episode_id, v_series_id, p_session_id, auth.uid(),
      (now() at time zone 'UTC')::date
    )
    on conflict (episode_id, session_id, view_day) do nothing;
    v_qualified_at := now();
  end if;

  return query
  select
    (
      select count(*)::bigint
      from public.episode_view_events ev
      where ev.series_id = v_series_id
    ),
    (
      select count(distinct vs.session_id)::bigint
      from public.episode_view_sessions vs
      where vs.series_id = v_series_id
        and vs.is_playing
        and vs.last_seen_at >= now() - interval '90 seconds'
    ),
    (v_qualified_at is not null);
end;
$$;

revoke all on function public.heartbeat_episode_view(uuid, uuid, boolean) from public;
grant execute on function public.heartbeat_episode_view(uuid, uuid, boolean) to service_role;

create or replace function public.get_series_engagement(
  p_series_id uuid
)
returns table (
  total_views bigint,
  active_viewers bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select count(*)::bigint
       from public.episode_view_events ev
      where ev.series_id = p_series_id),
    (select count(distinct vs.session_id)::bigint
       from public.episode_view_sessions vs
      where vs.series_id = p_series_id
        and vs.is_playing
        and vs.last_seen_at >= now() - interval '90 seconds')
  where exists (
    select 1 from public.series s
    where s.id = p_series_id and s.status = 'published'
  );
$$;

revoke all on function public.get_series_engagement(uuid) from public;
grant execute on function public.get_series_engagement(uuid) to anon, authenticated;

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
      and vs.is_playing
      and vs.last_seen_at >= now() - interval '90 seconds'
  ) active on true
  where s.status = 'published'
    and s.id = any(p_series_ids);
end;
$$;

revoke all on function public.get_catalogue_engagement(uuid[]) from public;
grant execute on function public.get_catalogue_engagement(uuid[]) to anon, authenticated;
