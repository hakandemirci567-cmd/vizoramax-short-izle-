insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values
  ('series-artwork','series-artwork',false,10485760,
   array['image/jpeg','image/png','image/webp']::text[])
on conflict (id) do update
set name=excluded.name, public=false, file_size_limit=excluded.file_size_limit,
    allowed_mime_types=excluded.allowed_mime_types;

create table if not exists public.media_upload_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  producer_id uuid not null references public.producer_profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  episode_id uuid references public.episodes(id) on delete cascade,
  media_kind text not null check (media_kind in ('video','cover')),
  bucket_id text not null check (bucket_id in ('series-source','series-artwork')),
  object_path text not null unique,
  content_type text not null,
  declared_size_bytes bigint not null check (declared_size_bytes > 0),
  actual_size_bytes bigint check (actual_size_bytes is null or actual_size_bytes > 0),
  status text not null default 'pending'
    check (status in ('pending','completed','rejected','expired')),
  rejection_reason text,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  completed_at timestamptz,
  constraint media_upload_kind_target_check check (
    (media_kind = 'video' and bucket_id = 'series-source' and episode_id is not null)
    or
    (media_kind = 'cover' and bucket_id = 'series-artwork' and episode_id is null)
  )
);

create index if not exists media_upload_requests_user_created_idx
  on public.media_upload_requests(user_id, created_at desc);
create index if not exists media_upload_requests_status_expiry_idx
  on public.media_upload_requests(status, expires_at);

alter table public.media_upload_requests enable row level security;
revoke all on table public.media_upload_requests from public, anon, authenticated;
grant all on table public.media_upload_requests to service_role;

comment on table public.media_upload_requests is
'Server-only upload ticket ledger for signed media uploads, rate limiting and post-upload verification. No client role has table privileges.';
