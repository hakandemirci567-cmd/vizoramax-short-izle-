-- Accumulate active playback time from recent heartbeats instead of wall-clock time.
-- A long pause/background gap must not qualify a view by itself.

alter table public.episode_view_sessions
  add column if not exists active_seconds integer not null default 0
  check (active_seconds >= 0);

create or replace function public.heartbeat_episode_view(
  p_episode_id uuid,
  p_session_id uuid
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
  if p_episode_id is null or p_session_id is null then
    raise exception 'episode_id and session_id are required';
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
    started_at, last_seen_at, active_seconds
  )
  values (
    p_session_id, p_episode_id, v_series_id, auth.uid(),
    now(), now(), 0
  )
  on conflict (session_id, episode_id) do update
    set active_seconds = case
          when public.episode_view_sessions.last_seen_at >= now() - interval '45 seconds'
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
        and vs.last_seen_at >= now() - interval '90 seconds'
    ),
    (v_qualified_at is not null);
end;
$$;

revoke all on function public.heartbeat_episode_view(uuid, uuid) from public;
grant execute on function public.heartbeat_episode_view(uuid, uuid) to service_role;
