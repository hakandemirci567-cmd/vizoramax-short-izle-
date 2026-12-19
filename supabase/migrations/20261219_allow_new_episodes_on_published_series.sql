-- Allow active producers to add draft episodes to an already published series.
-- The episode itself remains draft until separately submitted and approved.

create or replace function public.producer_create_episode(
  p_series_id uuid,
  p_episode_number integer,
  p_title text,
  p_synopsis text default null,
  p_duration_seconds integer default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_episode_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_episode_number is null or p_episode_number < 1 then
    raise exception 'Episode number must be positive';
  end if;
  if length(trim(coalesce(p_title, ''))) not between 1 and 140 then
    raise exception 'Episode title must be between 1 and 140 characters';
  end if;
  if p_duration_seconds is not null and (p_duration_seconds < 1 or p_duration_seconds > 7200) then
    raise exception 'Invalid episode duration';
  end if;
  if length(coalesce(p_synopsis, '')) > 2000 then
    raise exception 'Episode synopsis is too long';
  end if;

  if not exists (
    select 1
    from public.series s
    join public.producer_profiles p on p.id = s.producer_id
    where s.id = p_series_id
      and p.user_id = auth.uid()
      and p.account_status = 'active'
      and s.status in ('draft', 'published')
  ) then
    raise exception 'An owned draft or published series is required' using errcode = '42501';
  end if;

  insert into public.episodes (
    series_id, episode_number, title, synopsis, duration_seconds, status
  ) values (
    p_series_id, p_episode_number, trim(p_title),
    nullif(trim(coalesce(p_synopsis, '')), ''), p_duration_seconds, 'draft'
  )
  returning id into v_episode_id;

  return v_episode_id;
end;
$$;

create or replace function public.producer_update_episode_draft(
  p_episode_id uuid,
  p_episode_number integer,
  p_title text,
  p_synopsis text default null,
  p_duration_seconds integer default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_episode_number is null or p_episode_number < 1 then
    raise exception 'Episode number must be positive';
  end if;
  if length(trim(coalesce(p_title, ''))) not between 1 and 140 then
    raise exception 'Invalid episode title';
  end if;
  if p_duration_seconds is not null and (p_duration_seconds < 1 or p_duration_seconds > 7200) then
    raise exception 'Invalid episode duration';
  end if;
  if length(coalesce(p_synopsis, '')) > 2000 then
    raise exception 'Episode synopsis is too long';
  end if;

  update public.episodes e
  set episode_number = p_episode_number,
      title = trim(p_title),
      synopsis = nullif(trim(coalesce(p_synopsis, '')), ''),
      duration_seconds = p_duration_seconds,
      updated_at = now()
  where e.id = p_episode_id
    and e.status = 'draft'
    and exists (
      select 1
      from public.series s
      join public.producer_profiles p on p.id = s.producer_id
      where s.id = e.series_id
        and s.status in ('draft', 'published')
        and p.user_id = auth.uid()
        and p.account_status = 'active'
    );

  if not found then
    raise exception 'Draft episode not found or not editable' using errcode = '42501';
  end if;
end;
$$;

grant execute on function public.producer_create_episode(uuid, integer, text, text, integer) to authenticated;
grant execute on function public.producer_update_episode_draft(uuid, integer, text, text, integer) to authenticated;
