-- VizoraMax Short: producer portal RPCs
-- Client-side direct writes stay closed. Producers can only manage their own drafts
-- and submit them for review; publication remains an MFA-protected admin action.

create or replace function public.producer_create_series(
  p_title text,
  p_slug text,
  p_synopsis text default null,
  p_cover_path text default null,
  p_original_language text default 'tr'
)
returns uuid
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
  if length(trim(coalesce(p_title, ''))) not between 2 and 140 then
    raise exception 'Series title must be between 2 and 140 characters';
  end if;
  if p_slug is null or p_slug !~ '^[a-z0-9]+(?:-[a-z0-9]+)*$' or length(p_slug) > 160 then
    raise exception 'Slug must contain lowercase letters, numbers and single hyphens';
  end if;
  if length(coalesce(p_synopsis, '')) > 3000 then
    raise exception 'Synopsis is too long';
  end if;

  select id into v_producer_id
  from public.producer_profiles
  where user_id = auth.uid() and account_status = 'active';

  if v_producer_id is null then
    raise exception 'An active producer account is required' using errcode = '42501';
  end if;

  insert into public.series (
    producer_id, title, slug, synopsis, cover_path, content_type,
    original_language, status
  ) values (
    v_producer_id, trim(p_title), p_slug, nullif(trim(coalesce(p_synopsis, '')), ''),
    nullif(trim(coalesce(p_cover_path, '')), ''), 'partner',
    coalesce(nullif(trim(p_original_language), ''), 'tr'), 'draft'
  )
  returning id into v_series_id;

  return v_series_id;
end;
$$;

create or replace function public.producer_update_series_draft(
  p_series_id uuid,
  p_title text,
  p_slug text,
  p_synopsis text default null,
  p_cover_path text default null,
  p_original_language text default 'tr'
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
  if length(trim(coalesce(p_title, ''))) not between 2 and 140 then
    raise exception 'Series title must be between 2 and 140 characters';
  end if;
  if p_slug is null or p_slug !~ '^[a-z0-9]+(?:-[a-z0-9]+)*$' or length(p_slug) > 160 then
    raise exception 'Invalid slug';
  end if;
  if length(coalesce(p_synopsis, '')) > 3000 then
    raise exception 'Synopsis is too long';
  end if;

  update public.series s
  set title = trim(p_title),
      slug = p_slug,
      synopsis = nullif(trim(coalesce(p_synopsis, '')), ''),
      cover_path = nullif(trim(coalesce(p_cover_path, '')), ''),
      original_language = coalesce(nullif(trim(p_original_language), ''), 'tr'),
      updated_at = now()
  from public.producer_profiles p
  where s.id = p_series_id
    and s.producer_id = p.id
    and p.user_id = auth.uid()
    and p.account_status = 'active'
    and s.status = 'draft';

  if not found then
    raise exception 'Draft series not found or not editable' using errcode = '42501';
  end if;
end;
$$;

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
      and s.status = 'draft'
  ) then
    raise exception 'An editable draft series is required' using errcode = '42501';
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
        and s.status = 'draft'
        and p.user_id = auth.uid()
        and p.account_status = 'active'
    );

  if not found then
    raise exception 'Draft episode not found or not editable' using errcode = '42501';
  end if;
end;
$$;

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
      and exists (select 1 from public.episodes e where e.series_id = s.id)
  ) then
    raise exception 'Series must be an editable draft with at least one episode' using errcode = '42501';
  end if;

  update public.series
  set status = 'review', updated_at = now()
  where id = p_series_id and status = 'draft';

  update public.episodes
  set status = 'review', updated_at = now()
  where series_id = p_series_id and status = 'draft';
end;
$$;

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
    raise exception 'Episode is not eligible for submission' using errcode = '42501';
  end if;
end;
$$;

revoke all on function public.producer_create_series(text, text, text, text, text) from public, anon;
revoke all on function public.producer_update_series_draft(uuid, text, text, text, text, text) from public, anon;
revoke all on function public.producer_create_episode(uuid, integer, text, text, integer) from public, anon;
revoke all on function public.producer_update_episode_draft(uuid, integer, text, text, integer) from public, anon;
revoke all on function public.producer_submit_series_for_review(uuid) from public, anon;
revoke all on function public.producer_submit_episode_for_review(uuid) from public, anon;

grant execute on function public.producer_create_series(text, text, text, text, text) to authenticated;
grant execute on function public.producer_update_series_draft(uuid, text, text, text, text, text) to authenticated;
grant execute on function public.producer_create_episode(uuid, integer, text, text, integer) to authenticated;
grant execute on function public.producer_update_episode_draft(uuid, integer, text, text, integer) to authenticated;
grant execute on function public.producer_submit_series_for_review(uuid) to authenticated;
grant execute on function public.producer_submit_episode_for_review(uuid) to authenticated;

comment on function public.producer_submit_series_for_review(uuid) is
  'Producer may submit own draft series with at least one episode; cannot publish.';
