-- VizoraMax Short: producer RPC input hardening
-- Cover paths can only be attached after a real private Storage object has been uploaded
-- through producer_set_series_cover_asset().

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
  if p_slug is null or p_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' or length(p_slug) > 160 then
    raise exception 'Slug must contain lowercase letters, numbers and single hyphens';
  end if;
  if length(coalesce(p_synopsis, '')) > 3000 then
    raise exception 'Synopsis is too long';
  end if;
  if nullif(trim(coalesce(p_cover_path, '')), '') is not null then
    raise exception 'Create the series first, then upload and attach its cover image';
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
    v_producer_id, trim(p_title), p_slug,
    nullif(trim(coalesce(p_synopsis, '')), ''), null, 'partner',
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
  if p_slug is null or p_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' or length(p_slug) > 160 then
    raise exception 'Invalid slug';
  end if;
  if length(coalesce(p_synopsis, '')) > 3000 then
    raise exception 'Synopsis is too long';
  end if;
  if nullif(trim(coalesce(p_cover_path, '')), '') is not null then
    raise exception 'Use producer_set_series_cover_asset after uploading a verified cover image';
  end if;

  update public.series s
  set title = trim(p_title),
      slug = p_slug,
      synopsis = nullif(trim(coalesce(p_synopsis, '')), ''),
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

revoke all on function public.producer_create_series(text, text, text, text, text) from public, anon;
revoke all on function public.producer_update_series_draft(uuid, text, text, text, text, text) from public, anon;
grant execute on function public.producer_create_series(text, text, text, text, text) to authenticated;
grant execute on function public.producer_update_series_draft(uuid, text, text, text, text, text) to authenticated;
