-- VizoraMax Short: final media attachment and submission checks
-- Keeps uploaded object paths server-verified before a producer can submit content.

-- Fix entity type: the physical table is "episodes", while the audit enum is singular.
create or replace function public.log_content_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_entity_type text;
  v_series_id uuid;
  v_producer_id uuid;
  v_from_status text;
  v_event_type text;
begin
  v_entity_type := case when tg_table_name = 'episodes' then 'episode' else 'series' end;

  if tg_op = 'INSERT' then
    v_from_status := null;
  else
    v_from_status := old.status;
    if v_from_status is not distinct from new.status then
      return new;
    end if;
  end if;

  if v_entity_type = 'series' then
    v_series_id := new.id;
    v_producer_id := new.producer_id;
  else
    v_series_id := new.series_id;
    select s.producer_id into v_producer_id
    from public.series s where s.id = new.series_id;
  end if;

  v_event_type := case
    when new.status = 'review' then 'submitted'
    when new.status = 'published' then 'approved_published'
    when new.status = 'draft' and v_from_status = 'review' then 'returned_to_draft'
    when new.status = 'archived' then 'archived'
    else 'status_changed'
  end;

  insert into public.content_review_events (
    entity_type, entity_id, series_id, producer_id,
    from_status, to_status, event_type, actor_user_id
  ) values (
    v_entity_type, new.id, v_series_id, v_producer_id,
    v_from_status, new.status, v_event_type, auth.uid()
  );

  return new;
end;
$$;

-- Attach an uploaded private video object to an owned draft episode.
create or replace function public.producer_set_episode_video_asset(
  p_episode_id uuid,
  p_video_path text,
  p_duration_seconds integer default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_producer_id uuid;
  v_series_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_video_path is null or length(p_video_path) > 500 or p_video_path like '%..%' then
    raise exception 'Invalid video path';
  end if;
  if p_duration_seconds is not null and (p_duration_seconds < 1 or p_duration_seconds > 7200) then
    raise exception 'Invalid video duration';
  end if;

  select p.id, s.id into v_producer_id, v_series_id
  from public.episodes e
  join public.series s on s.id = e.series_id
  join public.producer_profiles p on p.id = s.producer_id
  where e.id = p_episode_id
    and e.status = 'draft'
    and s.status in ('draft', 'published')
    and p.user_id = auth.uid()
    and p.account_status = 'active';

  if v_producer_id is null then
    raise exception 'Owned draft episode not found' using errcode = '42501';
  end if;

  if p_video_path !~ ('^' || v_producer_id::text || '/' || v_series_id::text || '/' || p_episode_id::text || '/[^/]+$') then
    raise exception 'Video path does not match the episode';
  end if;

  if not exists (
    select 1 from storage.objects o
    where o.bucket_id = 'vizoramax-private-videos'
      and o.name = p_video_path
  ) then
    raise exception 'Uploaded video object not found';
  end if;

  update public.episodes
  set video_asset_path = p_video_path,
      duration_seconds = coalesce(p_duration_seconds, duration_seconds),
      updated_at = now()
  where id = p_episode_id and status = 'draft';
end;
$$;

-- Attach an uploaded private cover image to an owned draft series.
create or replace function public.producer_set_series_cover_asset(
  p_series_id uuid,
  p_cover_path text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_producer_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_cover_path is null or length(p_cover_path) > 500 or p_cover_path like '%..%' then
    raise exception 'Invalid cover path';
  end if;

  select p.id into v_producer_id
  from public.series s
  join public.producer_profiles p on p.id = s.producer_id
  where s.id = p_series_id
    and s.status = 'draft'
    and p.user_id = auth.uid()
    and p.account_status = 'active';

  if v_producer_id is null then
    raise exception 'Owned draft series not found' using errcode = '42501';
  end if;

  if p_cover_path !~ ('^' || v_producer_id::text || '/' || p_series_id::text || '/[^/]+$') then
    raise exception 'Cover path does not match the series';
  end if;

  if not exists (
    select 1 from storage.objects o
    where o.bucket_id = 'vizoramax-private-covers'
      and o.name = p_cover_path
  ) then
    raise exception 'Uploaded cover object not found';
  end if;

  update public.series
  set cover_path = p_cover_path, updated_at = now()
  where id = p_series_id and status = 'draft';
end;
$$;

-- A series cannot enter review until every draft episode has an uploaded video object.
create or replace function public.producer_submit_series_for_review(p_series_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if not exists (
    select 1
    from public.series s
    join public.producer_profiles p on p.id = s.producer_id
    where s.id = p_series_id
      and p.user_id = auth.uid()
      and p.account_status = 'active'
      and s.status = 'draft'
  ) then
    raise exception 'Owned draft series not found' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.episodes e
    where e.series_id = p_series_id
  ) then
    raise exception 'At least one episode is required';
  end if;

  if exists (
    select 1
    from public.episodes e
    left join storage.objects o
      on o.bucket_id = 'vizoramax-private-videos'
     and o.name = e.video_asset_path
    where e.series_id = p_series_id
      and (e.status = 'draft')
      and (e.video_asset_path is null or o.id is null)
  ) then
    raise exception 'Every draft episode must have a verified uploaded video';
  end if;

  update public.series set status = 'review', updated_at = now()
  where id = p_series_id and status = 'draft';

  update public.episodes set status = 'review', updated_at = now()
  where series_id = p_series_id and status = 'draft';
end;
$$;

-- Additional episodes for published series also need a verified video before review.
create or replace function public.producer_submit_episode_for_review(p_episode_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  update public.episodes e
  set status = 'review', updated_at = now()
  where e.id = p_episode_id
    and e.status = 'draft'
    and e.video_asset_path is not null
    and exists (
      select 1
      from storage.objects o
      where o.bucket_id = 'vizoramax-private-videos'
        and o.name = e.video_asset_path
    )
    and exists (
      select 1
      from public.series s
      join public.producer_profiles p on p.id = s.producer_id
      where s.id = e.series_id
        and s.status in ('review', 'published')
        and p.user_id = auth.uid()
        and p.account_status = 'active'
    );

  if not found then
    raise exception 'Episode needs an uploaded video and an eligible owned series' using errcode = '42501';
  end if;
end;
$$;

revoke all on function public.producer_set_episode_video_asset(uuid, text, integer) from public, anon;
revoke all on function public.producer_set_series_cover_asset(uuid, text) from public, anon;
revoke all on function public.producer_submit_series_for_review(uuid) from public, anon;
revoke all on function public.producer_submit_episode_for_review(uuid) from public, anon;

grant execute on function public.producer_set_episode_video_asset(uuid, text, integer) to authenticated;
grant execute on function public.producer_set_series_cover_asset(uuid, text) to authenticated;
grant execute on function public.producer_submit_series_for_review(uuid) to authenticated;
grant execute on function public.producer_submit_episode_for_review(uuid) to authenticated;
