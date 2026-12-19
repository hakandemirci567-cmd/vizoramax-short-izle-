-- VizoraMax Short: episode engagement and ranking foundation
-- Apply only after reviewing in a Supabase staging project.
-- Counts are qualified client sessions, not fraud-proof until requests are routed
-- through a rate-limited Edge Function with bot/device abuse controls.

create table if not exists public.episode_view_sessions (
  session_id uuid not null,
  episode_id uuid not null references public.episodes(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  viewer_id uuid references auth.users(id) on delete set null,
  started_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  qualified_at timestamptz,
  primary key (session_id, episode_id)
);

create table if not exists public.episode_view_events (
  id bigint generated always as identity primary key,
  episode_id uuid not null references public.episodes(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  session_id uuid not null,
  viewer_id uuid references auth.users(id) on delete set null,
  view_day date not null,
  viewed_at timestamptz not null default now(),
  unique (episode_id, session_id, view_day)
);

create index if not exists idx_episode_view_events_series_day
  on public.episode_view_events(series_id, view_day desc);
create index if not exists idx_episode_view_sessions_active
  on public.episode_view_sessions(series_id, last_seen_at desc);

alter table public.episode_view_sessions enable row level security;
alter table public.episode_view_events enable row level security;

-- No direct client writes or reads. Only the narrowly scoped RPCs below are exposed.
revoke all on public.episode_view_sessions from anon, authenticated;
revoke all on public.episode_view_events from anon, authenticated;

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
  v_started_at timestamptz;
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
    session_id, episode_id, series_id, viewer_id, started_at, last_seen_at
  )
  values (
    p_session_id, p_episode_id, v_series_id, auth.uid(), now(), now()
  )
  on conflict (session_id, episode_id) do update
    set last_seen_at = now(),
        viewer_id = coalesce(public.episode_view_sessions.viewer_id, excluded.viewer_id);

  select started_at, qualified_at
    into v_started_at, v_qualified_at
  from public.episode_view_sessions
  where session_id = p_session_id
    and episode_id = p_episode_id
  for update;

  if v_qualified_at is null and now() - v_started_at >= interval '30 seconds' then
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
grant execute on function public.heartbeat_episode_view(uuid, uuid) to anon, authenticated;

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
        and vs.last_seen_at >= now() - interval '90 seconds')
  where exists (
    select 1 from public.series s
    where s.id = p_series_id and s.status = 'published'
  );
$$;

revoke all on function public.get_series_engagement(uuid) from public;
grant execute on function public.get_series_engagement(uuid) to anon, authenticated;

create or replace function public.get_series_ranking(
  p_period_days integer default 7,
  p_result_limit integer default 50
)
returns table (
  rank bigint,
  series_id uuid,
  title text,
  cover_path text,
  period_views bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_period_days not in (1, 7, 20, 30, 0) then
    raise exception 'period_days must be 1, 7, 20, 30 or 0 (all time)';
  end if;

  return query
  with counts as (
    select
      s.id,
      s.title,
      s.cover_path,
      count(ev.id)::bigint as views
    from public.series s
    left join public.episode_view_events ev
      on ev.series_id = s.id
     and (p_period_days = 0 or ev.viewed_at >= now() - make_interval(days => p_period_days))
    where s.status = 'published'
    group by s.id, s.title, s.cover_path
  ),
  ranked as (
    select
      row_number() over (order by counts.views desc, counts.title asc) as position,
      counts.id,
      counts.title,
      counts.cover_path,
      counts.views
    from counts
  )
  select ranked.position, ranked.id, ranked.title, ranked.cover_path, ranked.views
  from ranked
  order by ranked.position
  limit greatest(1, least(coalesce(p_result_limit, 50), 100));
end;
$$;

revoke all on function public.get_series_ranking(integer, integer) from public;
grant execute on function public.get_series_ranking(integer, integer) to anon, authenticated;

-- Cleanup should be scheduled by a trusted server/cron job; never grant it to clients.
create or replace function public.cleanup_stale_episode_view_sessions()
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted bigint;
begin
  delete from public.episode_view_sessions
  where last_seen_at < now() - interval '2 days';
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

revoke all on function public.cleanup_stale_episode_view_sessions() from public, anon, authenticated;
