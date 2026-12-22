insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values
  (
    'series-source',
    'series-source',
    false,
    536870912,
    array['video/mp4','video/quicktime','video/webm']::text[]
  ),
  (
    'series-streams',
    'series-streams',
    false,
    134217728,
    array[
      'application/vnd.apple.mpegurl',
      'audio/mpegurl',
      'video/mp2t',
      'video/mp4',
      'video/iso.segment'
    ]::text[]
  )
on conflict (id) do update
set
  name = excluded.name,
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;
