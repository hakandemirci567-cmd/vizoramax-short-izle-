-- VizoraMax Short: private media storage for producer uploads
-- Files are never public. Viewer playback must use short-lived signed URLs
-- created by a trusted server/Edge Function after checking publication and entitlement.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('vizoramax-private-videos', 'vizoramax-private-videos', false, 536870912,
   array['video/mp4', 'video/webm', 'video/quicktime']),
  ('vizoramax-private-covers', 'vizoramax-private-covers', false, 20971520,
   array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Video path: producer_profile_uuid/series_uuid/episode_uuid/file.ext
drop policy if exists producer_upload_own_draft_video on storage.objects;
create policy producer_upload_own_draft_video
on storage.objects for insert to authenticated
with check (
  bucket_id = 'vizoramax-private-videos'
  and array_length(storage.foldername(name), 1) = 3
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    join public.episodes e on e.series_id = s.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and e.id::text = (storage.foldername(name))[3]
      and s.status in ('draft', 'published')
      and e.status = 'draft'
  )
);

drop policy if exists producer_read_own_private_video on storage.objects;
create policy producer_read_own_private_video
on storage.objects for select to authenticated
using (
  bucket_id = 'vizoramax-private-videos'
  and array_length(storage.foldername(name), 1) = 3
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    join public.episodes e on e.series_id = s.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and e.id::text = (storage.foldername(name))[3]
  )
);

drop policy if exists producer_update_own_draft_video on storage.objects;
create policy producer_update_own_draft_video
on storage.objects for update to authenticated
using (
  bucket_id = 'vizoramax-private-videos'
  and array_length(storage.foldername(name), 1) = 3
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    join public.episodes e on e.series_id = s.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and e.id::text = (storage.foldername(name))[3]
      and s.status in ('draft', 'published')
      and e.status = 'draft'
  )
)
with check (
  bucket_id = 'vizoramax-private-videos'
  and array_length(storage.foldername(name), 1) = 3
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    join public.episodes e on e.series_id = s.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and e.id::text = (storage.foldername(name))[3]
      and s.status in ('draft', 'published')
      and e.status = 'draft'
  )
);

drop policy if exists producer_delete_own_draft_video on storage.objects;
create policy producer_delete_own_draft_video
on storage.objects for delete to authenticated
using (
  bucket_id = 'vizoramax-private-videos'
  and array_length(storage.foldername(name), 1) = 3
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    join public.episodes e on e.series_id = s.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and e.id::text = (storage.foldername(name))[3]
      and s.status in ('draft', 'published')
      and e.status = 'draft'
  )
);

-- Cover path: producer_profile_uuid/series_uuid/file.ext
drop policy if exists producer_upload_own_draft_cover on storage.objects;
create policy producer_upload_own_draft_cover
on storage.objects for insert to authenticated
with check (
  bucket_id = 'vizoramax-private-covers'
  and array_length(storage.foldername(name), 1) = 2
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and s.status = 'draft'
  )
);

drop policy if exists producer_read_own_private_cover on storage.objects;
create policy producer_read_own_private_cover
on storage.objects for select to authenticated
using (
  bucket_id = 'vizoramax-private-covers'
  and array_length(storage.foldername(name), 1) = 2
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
  )
);

drop policy if exists producer_update_own_draft_cover on storage.objects;
create policy producer_update_own_draft_cover
on storage.objects for update to authenticated
using (
  bucket_id = 'vizoramax-private-covers'
  and array_length(storage.foldername(name), 1) = 2
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and s.status = 'draft'
  )
)
with check (
  bucket_id = 'vizoramax-private-covers'
  and array_length(storage.foldername(name), 1) = 2
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and s.status = 'draft'
  )
);

drop policy if exists producer_delete_own_draft_cover on storage.objects;
create policy producer_delete_own_draft_cover
on storage.objects for delete to authenticated
using (
  bucket_id = 'vizoramax-private-covers'
  and array_length(storage.foldername(name), 1) = 2
  and exists (
    select 1
    from public.producer_profiles p
    join public.series s on s.producer_id = p.id
    where p.user_id = auth.uid()
      and p.account_status = 'active'
      and p.id::text = (storage.foldername(name))[1]
      and s.id::text = (storage.foldername(name))[2]
      and s.status = 'draft'
  )
);

-- No anonymous SELECT policy is created for either bucket.
-- Supabase service-role access must remain server-side only.
